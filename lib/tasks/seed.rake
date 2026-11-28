namespace :db do
  namespace :seed do
    Dir[Rails.root.join('db/seeds/*.rb')].each do |file|
      name = File.basename(file, '.rb')
      desc "Load db/seeds/#{name}.rb"
      task name.to_sym => :environment do
        load file
      end
    end
  end
end
