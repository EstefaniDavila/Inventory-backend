# frozen_string_literal: true

require "digest/md5"
require "erb"
require "json"
require "net/http"
require "uri"

module ActiveStorage
  # Active Storage service backed by Supabase Storage REST API.
  class Service::SupabaseService < Service
    def initialize(url:, secret_key:, bucket:, public: true, **_options)
      @url = url.to_s.sub(%r{/+\z}, "")
      @secret_key = secret_key.to_s
      @bucket = bucket.to_s
      @public = ActiveModel::Type::Boolean.new.cast(public)
    end

    def upload(key, io, checksum: nil, content_type: nil, **_options)
      instrument :upload, key: key, checksum: checksum do
        io.rewind if io.respond_to?(:rewind)
        data = io.read

        if checksum.present? && Digest::MD5.base64digest(data) != checksum
          raise ActiveStorage::IntegrityError
        end

        uri = object_uri(key)
        req = Net::HTTP::Post.new(uri)
        apply_auth_headers(req)
        req["Content-Type"] = content_type.presence || "application/octet-stream"
        req["x-upsert"] = "true"
        req.body = data

        res = perform_request(uri, req)
        unless res.is_a?(Net::HTTPSuccess)
          raise "Supabase Storage upload failed (#{res.code}): #{res.body}"
        end
      end
    end

    def download(key, &block)
      if block_given?
        instrument :streaming_download, key: key do
          data = fetch_object(key)
          yield data
        end
      else
        instrument :download, key: key do
          fetch_object(key)
        end
      end
    end

    def download_chunk(key, range)
      instrument :download_chunk, key: key, range: range do
        fetch_object(key, range: range)
      end
    end

    def delete(key)
      instrument :delete, key: key do
        uri = URI.parse("#{@url}/storage/v1/object/#{ERB::Util.url_encode(@bucket)}")
        req = Net::HTTP::Delete.new(uri)
        apply_auth_headers(req)
        req["Content-Type"] = "application/json"
        req.body = { prefixes: [ key ] }.to_json

        perform_request(uri, req)
      end
    end

    def delete_prefixed(prefix)
      instrument :delete_prefixed, prefix: prefix do
        list_uri = URI.parse("#{@url}/storage/v1/object/list/#{ERB::Util.url_encode(@bucket)}")
        list_req = Net::HTTP::Post.new(list_uri)
        apply_auth_headers(list_req)
        list_req["Content-Type"] = "application/json"
        list_req.body = { prefix: prefix, limit: 1000 }.to_json

        list_res = perform_request(list_uri, list_req)
        return unless list_res.is_a?(Net::HTTPSuccess)

        items = JSON.parse(list_res.body)
        keys = items.filter_map { |item| item["name"].present? ? "#{prefix}#{item['name']}".sub(%r{\A/+}, "") : nil }
        return if keys.empty?

        del_uri = URI.parse("#{@url}/storage/v1/object/#{ERB::Util.url_encode(@bucket)}")
        del_req = Net::HTTP::Delete.new(del_uri)
        apply_auth_headers(del_req)
        del_req["Content-Type"] = "application/json"
        del_req.body = { prefixes: keys }.to_json
        perform_request(del_uri, del_req)
      end
    end

    def exist?(key)
      instrument :exist, key: key do |payload|
        uri = object_uri(key)
        req = Net::HTTP::Head.new(uri)
        apply_auth_headers(req)
        res = perform_request(uri, req)
        answer = res.is_a?(Net::HTTPSuccess)
        payload[:exist] = answer
        answer
      end
    end

    private

    def public_url(key, **_options)
      "#{@url}/storage/v1/object/public/#{ERB::Util.url_encode(@bucket)}/#{escape_key(key)}"
    end

    def private_url(key, expires_in:, **_options)
      uri = URI.parse("#{@url}/storage/v1/object/sign/#{ERB::Util.url_encode(@bucket)}/#{escape_key(key)}")
      req = Net::HTTP::Post.new(uri)
      apply_auth_headers(req)
      req["Content-Type"] = "application/json"
      req.body = { expiresIn: expires_in.to_i }.to_json

      res = perform_request(uri, req)
      raise "Supabase Storage sign failed (#{res.code}): #{res.body}" unless res.is_a?(Net::HTTPSuccess)

      signed_path = JSON.parse(res.body)["signedURL"]
      "#{@url}/storage/v1#{signed_path}"
    end

    def fetch_object(key, range: nil)
      uri = object_uri(key)
      req = Net::HTTP::Get.new(uri)
      apply_auth_headers(req)
      req["Range"] = "bytes=#{range.begin}-#{range.end}" if range

      res = perform_request(uri, req)
      if res.code.to_i == 404 || (res.code.to_i == 400 && res.body.to_s.include?("not_found"))
        raise ActiveStorage::FileNotFoundError
      end
      raise "Supabase Storage download failed (#{res.code}): #{res.body}" unless res.is_a?(Net::HTTPSuccess)

      res.body.force_encoding(Encoding::BINARY)
    end

    def object_uri(key)
      URI.parse("#{@url}/storage/v1/object/#{ERB::Util.url_encode(@bucket)}/#{escape_key(key)}")
    end

    def escape_key(key)
      key.to_s.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
    end

    def apply_auth_headers(req)
      req["apikey"] = @secret_key
      req["Authorization"] = "Bearer #{@secret_key}"
    end

    def perform_request(uri, req)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 30) do |http|
        http.request(req)
      end
    end
  end
end
