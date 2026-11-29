# Generate CSV independently of Python's writer for Sniffer.has_header tests.
require 'csv'
require 'json'

cases = []
["\n", "\r\n", "\r"].each do |separator|
  [false, true].each do |header|
    [false, true].each do |quoted|
      rows = (1..8).map { |i| [i.to_s, (i * 10).to_s, (i * 100).to_s] }
      rows.unshift(%w[name quantity price]) if header
      data = CSV.generate(row_sep: separator, force_quotes: quoted) do |csv|
        rows.each { |row| csv << row }
      end
      [false, true].each do |terminated|
        sample = terminated ? data : data.delete_suffix(separator)
        cases << { 'sample' => sample, 'rows' => rows, 'has_header' => header }
      end
    end
  end
end
puts JSON.generate(cases)
