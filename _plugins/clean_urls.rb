# frozen_string_literal: true

# Clean URLs: links without ".html", and a real page for every browse filter,
# e.g. /browse/subject/Fairy-tales instead of /browse.html#subject:Fairy%20tales.
# GitHub Pages serves "name.html" at "/name", so files keep their names.

require 'erb'

module CleanUrls
  # URL folder => metadata field
  DIRS = { 'subject' => 'subject', 'genre' => 'genre', 'publisher' => 'publisher',
           'creator' => 'creator', 'display' => 'display_template' }.freeze

  # file name part; _includes/js/filter-url.js uses the same rule
  def self.slug(value)
    value.strip.delete('?#').gsub(' -- ', '--').tr(' /', '--').sub(/\.+\z/, '')
  end

  def self.encode(value)
    ERB::Util.url_encode(slug(value)).gsub('%28', '(').gsub('%29', ')')
  end

  module Filters
    def browse_path(value, field)
      "/browse/#{DIRS.key(field)}/#{CleanUrls.encode(value)}"
    end
  end

  class Generator < Jekyll::Generator
    priority :low

    def generate(site)
      items = site.data[site.config['metadata']].select { |i| i['objectid'] }
      browse = site.pages.find { |p| p.data['layout'] == 'browse' }
      # fallback in case the host sends /browse to the browse/ folder instead of browse.html
      index = Jekyll::PageWithoutAFile.new(site, site.source, 'browse', 'index.html')
      index.content = browse.content
      index.data.merge!('layout' => 'browse', 'title' => 'Browse')
      site.pages << index
      DIRS.each do |dir, field|
        values = items.flat_map { |i| i[field].to_s.split(';') }.map(&:strip).reject(&:empty?)
        # the home page links lowercase terms, so build those too
        pages = (values + values.map(&:downcase)).uniq.group_by { |v| CleanUrls.slug(v) }
        pages.each { |slug, group| site.pages << FilterPage.new(site, browse, dir, slug, "#{field}:#{group.first}") }
      end
    end
  end

  class FilterPage < Jekyll::PageWithoutAFile
    def initialize(site, browse, dir, slug, filter)
      super(site, site.source, "browse/#{dir}", "#{slug}.html")
      self.content = browse.content
      data.merge!('layout' => 'browse', 'title' => 'Browse', 'filter' => filter)
    end
  end

  def self.rewrite(page)
    return unless %w[.html .xml].include?(page.output_ext) && page.output

    base = page.site.baseurl.to_s
    host = page.site.config['url'].to_s
    out = page.output
    out = out.gsub(%r{(href="#{Regexp.escape(base)}/browse)\.html#(\w+):([^"]*)"}) do
      prefix = Regexp.last_match(1)
      field = Regexp.last_match(2)
      value = Regexp.last_match(3)
      value = URI::DEFAULT_PARSER.unescape(value).force_encoding('UTF-8')
      dir = DIRS.key(field)
      dir && !value.empty? ? "#{prefix}/#{dir}/#{encode(value)}\"" : "#{prefix}\""
    end
    out = out.gsub(%r{((?:href|action)="(?:#{Regexp.escape(host)})?#{Regexp.escape(base)}/(?:[^":?#]*/)?)index\.html(?=["?#])}, '\1')
    out = out.gsub(%r{((?:href|action)="(?:#{Regexp.escape(host)})?/[^"?#]*?)\.html(?=["?#])}, '\1')
    page.output = out.gsub(%r{(#{Regexp.escape(host + base)}/[^"'<>\s?#]*?)\.html(?=["'<?#])}, '\1')
  end
end

Liquid::Template.register_filter(CleanUrls::Filters)

Jekyll::Hooks.register :pages, :post_render do |page|
  CleanUrls.rewrite(page)
end
