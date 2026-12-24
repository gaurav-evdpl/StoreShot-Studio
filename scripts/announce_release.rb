# frozen_string_literal: true

# Shows where to get the build and what to check, in the places people look:
#   1. a short block at the end of the log   2. a notice at the top of the run page
#   3. the run summary                       4. a comment on the merged PR (updated when the run is repeated)
#
# Reads build/release.json, written by report_links in the Fastfile.
#   REPO=owner/name RELEASE_PR=20 bundle exec ruby scripts/announce_release.rb

require "json"
require "open3"

release_file = File.expand_path("../build/release.json", __dir__)
unless File.exist?(release_file)
  puts "::warning title=TestFlight link::No link was reported. Open the build in App Store Connect."
  exit
end

release = JSON.parse(File.read(release_file, encoding: "UTF-8"))
notes_file = ENV["RELEASE_NOTES_FILE"].to_s
notes = File.exist?(notes_file) ? File.read(notes_file, encoding: "UTF-8").strip : ""
primary, *others = release["links"]
version = "#{release['version']} (#{release['build']})"

# Plain-text notes as Markdown. "@" is broken up so that a comment never notifies anyone by accident.
def markdown(notes)
  notes.gsub("@", "@\u200B").gsub(/^• /, "- ").gsub(/^([A-Z][A-Z' ]+)$/, "\n**\\1**\n").gsub(/\n{3,}/, "\n\n")
end

line = "═" * 72
puts line, "  #{release['title']}", "  Version #{version}", "", "  ▶ #{primary['label']}", "    #{primary['url']}"
puts "", "  #{release['next_step']}"
others.each { |l| puts "", "  #{l['label']}", "    #{l['url']}" }
puts line
puts "::notice title=#{version} · #{primary['label']}::#{primary['url']} · #{release['next_step']}"

body = <<~MARKDOWN
  ### #{release['title']}

  **Version #{version}**

  ### ➡️ [#{primary['label']}](#{primary['url']})
  #{release['next_step']}
  #{notes.empty? ? '' : "\n#{markdown(notes)}\n"}
  #{others.map { |l| "[#{l['label']}](#{l['url']})" }.join(' · ')}
MARKDOWN

summary = ENV["GITHUB_STEP_SUMMARY"].to_s
File.write(summary, "#{body}\n", mode: "a") unless summary.empty?

pr = ENV["RELEASE_PR"].to_s
exit if pr.empty?

def gh(*args, input: nil)
  out, err, status = Open3.capture3("gh", "api", *args, stdin_data: input.to_s)
  raise err.strip unless status.success?
  out
end

begin
  repo = ENV.fetch("REPO")
  marker = "<!-- release:#{ENV['STAGE']}:#{ENV['APP_VARIANT']} -->"
  payload = JSON.generate(body: "#{marker}\n#{body}")
  comments = JSON.parse(gh("--paginate", "--slurp", "repos/#{repo}/issues/#{pr}/comments")).flatten(1)
  mine = comments.find { |c| c.dig("user", "type") == "Bot" && c["body"].to_s.start_with?(marker) }
  if mine
    gh("-X", "PATCH", "repos/#{repo}/issues/comments/#{mine['id']}", "--input", "-", input: payload)
  else
    gh("-X", "POST", "repos/#{repo}/issues/#{pr}/comments", "--input", "-", input: payload)
  end
  puts "Posted on PR ##{pr}"
rescue StandardError => e
  puts "::warning title=PR comment::Could not comment on PR ##{pr}: #{e.message.gsub(/\s+/, ' ')}"
end
