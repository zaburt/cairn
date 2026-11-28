[ 'Day trip', 'Outside Ankara', 'Talk' ].each do |name|
  EventType.find_or_create_by!(name: name)
end
