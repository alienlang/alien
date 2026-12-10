#!/usr/bin/env ruby
# frozen_string_literal: true

# bench/web/bench_web_ruby.rb -- Matched Ruby (Puma + Sinatra / Puma + Rack) baseline for W1, W4, and W8a.

require 'cgi'
require 'optparse'
require 'socket'
require 'puma'
require 'puma/configuration'
require 'puma/launcher'

KV = {}
10_000.times { |i| KV[i] = "val-#{i}-tier#{i & 7}" }
KV.freeze

def safe_url(u)
  return '#blocked-url' if u.nil? || u.empty?

  u.each_byte do |b|
    return '#blocked-url' if b <= 31 || b == 127 || b == 92
  end
  return '#blocked-url' if u.start_with?('//')

  lu = u.downcase
  if lu.start_with?('http://', 'https://', 'mailto:') ||
     u.start_with?('/', './', '../', '#', '?')
    return u
  end

  '#blocked-url'
end

def render_w4_html(pg)
  out = String.new("<!doctype html><html><head><title>Page #{pg}</title></head><body><table><tbody>", capacity: 16_384)
  base = pg * 100
  100.times do |i|
    uid = base + i
    name = CGI.escapeHTML(%(User <#{uid}> & "quote" 'x'))
    raw_url = (i & 7).zero? ? "java\tscript:alert(1)" : "https://example.com/u/#{uid}"
    su = CGI.escapeHTML(safe_url(raw_url))
    out << %(<tr><td>#{uid}</td><td>#{name}</td><td><a href="#{su}">profile</a></td></tr>)
  end
  out << '</tbody></table></body></html>'
  out
end

def reserve_port(port)
  return port if port != 0

  srv = TCPServer.new('127.0.0.1', 0)
  p = srv.addr[1]
  srv.close
  p
end

def build_rack_app
  lambda do |env|
    path = env['PATH_INFO'] || '/'
    if path.start_with?('/users/')
      rest = path.byteslice(7, path.bytesize - 7)
      idx = rest.index('/posts/')
      if idx && idx > 0
        id_str = rest.byteslice(0, idx)
        if id_str.match?(/\A\d+\z/)
          slug = rest.byteslice(idx + 7, rest.bytesize - idx - 7)
          qs = env['QUERY_STRING'] || ''
          fmt = 'full'
          if qs.start_with?('fmt=')
            amp = qs.index('&')
            fmt = amp ? qs.byteslice(4, amp - 4) : qs.byteslice(4, qs.bytesize - 4)
            fmt = 'full' if fmt.empty?
          end
          body = %({"id":#{id_str},"slug":"#{slug}","fmt":"#{fmt}","ok":true})
          return [
            200,
            {
              'content-type' => 'application/json; charset=utf-8',
              'x-content-type-options' => 'nosniff',
              'x-frame-options' => 'DENY',
              'content-length' => body.bytesize.to_s
            },
            [body]
          ]
        end
      end
    elsif path.start_with?('/table/')
      pg_str = path.byteslice(7, path.bytesize - 7)
      if pg_str.match?(/\A\d+\z/)
        body = render_w4_html(pg_str.to_i)
        return [
          200,
          {
            'content-type' => 'text/html; charset=utf-8',
            'x-content-type-options' => 'nosniff',
            'content-length' => body.bytesize.to_s
          },
          [body]
        ]
      end
    elsif path.start_with?('/kv/')
      id_str = path.byteslice(4, path.bytesize - 4)
      if id_str.match?(/\A\d+\z/)
        id = id_str.to_i
        v = KV.fetch(id, 'missing')
        body = %({"k":#{id},"v":"#{v}"})
        return [
          200,
          {
            'content-type' => 'application/json; charset=utf-8',
            'content-length' => body.bytesize.to_s
          },
          [body]
        ]
      end
    end
    [404, { 'content-type' => 'text/plain', 'content-length' => '9' }, ['Not Found']]
  end
end

def build_sinatra_app
  require 'sinatra/base'

  Class.new(Sinatra::Base) do
    set :environment, :production
    set :logging, false
    set :dump_errors, false
    set :raise_errors, false
    set :show_exceptions, false
    set :protection, false

    get '/users/:id/posts/:slug' do
      id_str = params['id']
      halt 404, 'Not Found' unless id_str&.match?(/\A\d+\z/)
      fmt = params['fmt']
      fmt = 'full' if fmt.nil? || fmt.empty?
      headers(
        'Content-Type' => 'application/json; charset=utf-8',
        'X-Content-Type-Options' => 'nosniff',
        'X-Frame-Options' => 'DENY'
      )
      %({"id":#{id_str},"slug":"#{params['slug']}","fmt":"#{fmt}","ok":true})
    end

    get '/table/:page' do
      pg_str = params['page']
      halt 404, 'Not Found' unless pg_str&.match?(/\A\d+\z/)
      headers(
        'Content-Type' => 'text/html; charset=utf-8',
        'X-Content-Type-Options' => 'nosniff'
      )
      render_w4_html(pg_str.to_i)
    end

    get '/kv/:id' do
      id_str = params['id']
      halt 404, 'Not Found' unless id_str&.match?(/\A\d+\z/)
      id = id_str.to_i
      v = KV.fetch(id, 'missing')
      headers('Content-Type' => 'application/json; charset=utf-8')
      %({"k":#{id},"v":"#{v}"})
    end
  end
end

opts = { framework: 'sinatra', port: 0, workers: 4 }
OptionParser.new do |o|
  o.on('--framework=NAME', 'sinatra or rack') { |v| opts[:framework] = v }
  o.on('--port=PORT', Integer, 'TCP port (0 for ephemeral)') { |v| opts[:port] = v }
  o.on('--workers=N', Integer, 'Puma worker count') { |v| opts[:workers] = v }
end.parse!

port = reserve_port(opts[:port])
app = opts[:framework] == 'rack' ? build_rack_app : build_sinatra_app

# Announce READY once Puma accepts connections.
Thread.new do
  sleep 0.08
  deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 30.0
  while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
    begin
      s = TCPSocket.new('127.0.0.1', port)
      s.close
      $stdout.puts "READY #{port}"
      $stdout.flush
      break
    rescue SystemCallError
      sleep 0.03
    end
  end
end

conf = Puma::Configuration.new do |c|
  c.bind "tcp://127.0.0.1:#{port}"
  c.workers opts[:workers]
  c.threads 8, 24
  c.environment 'production'
  c.quiet true
  c.preload_app! true
  c.app app
end

Puma::Launcher.new(conf).run
