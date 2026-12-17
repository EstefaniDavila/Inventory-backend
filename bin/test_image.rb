# frozen_string_literal: true

require_relative '../config/environment'

p = Product.first
f = StringIO.new("fake-image-bytes")
p.image.attach(io: f, filename: "test.png", content_type: "image/png")
puts "Attached: #{p.image.attached?}"
puts "Content type: #{p.image.blob.content_type}"
puts "Byte size: #{p.image.blob.byte_size}"
p.image.purge
puts "Purged. Attached: #{p.image.attached?}"
