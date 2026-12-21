module ApplicationHelper
  # The test site (baba-test...) gets its own name and icons so both can be installed side by side.
  def test_site?
    ENV['APP_VARIANT'] == 'test' || request.host.match?(/-test\./)
  end

  def icon_path(name)
    "/#{test_site? ? name.sub('icon', 'icon-test') : name}"
  end

  def fmt_time(time)
    return unless time
    user = Current.user
    date = User::DATE_FORMATS.fetch(user&.date_format, User::DATE_FORMATS['dmy'])
    clock = User::TIME_FORMATS.fetch(user&.time_format, User::TIME_FORMATS['24h'])
    time.in_time_zone.strftime("#{date} #{clock}")
  end

  def fmt_date(date)
    return unless date
    date.strftime(User::DATE_FORMATS.fetch(Current.user&.date_format, User::DATE_FORMATS['dmy']))
  end

  def fmt_money(amount)
    "#{number_with_precision(amount, precision: 2)} TL"
  end

  def datetime_picker(form, attribute, **)
    user = Current.user
    value = form.object.public_send(attribute)&.in_time_zone&.strftime('%Y-%m-%dT%H:%M')
    form.text_field(attribute, value: value, class: 'input', **,
                               data: { controller: 'datetime', datetime_date_value: user&.date_format || 'dmy',
                                       datetime_time_value: user&.time_format || '24h', datetime_locale_value: I18n.locale })
  end

  # Date-only picker that follows the user's date format (used by report filters).
  def date_picker(form, attribute, value, **options)
    user = Current.user
    data = { controller: 'datetime', datetime_date_only_value: true, datetime_date_value: user&.date_format || 'dmy',
             datetime_time_value: user&.time_format || '24h', datetime_locale_value: I18n.locale }
    data.merge!(options.delete(:data) || {})
    form.text_field(attribute, value: value&.iso8601, class: 'input', **options, data: data)
  end

  def event_dates(event)
    return fmt_time(event.starts_at) unless event.ends_at
    "#{fmt_time(event.starts_at)} – #{fmt_time(event.ends_at)}"
  end

  def avatar_for(user, size = nil)
    classes = [ 'avatar', ("avatar-#{size}" if size) ].compact.join(' ')
    image_tag avatar_user_path(user, v: user.updated_at.to_i), alt: user.name, title: user.name,
                                                               class: classes, loading: 'lazy'
  end

  # The view-transition name pairs the tile on the event list with the one on the event page.
  def date_tile(event, large: false)
    start = event.starts_at.in_time_zone
    tag.span class: [ 'date-tile', ('date-tile-lg' if large) ], style: "view-transition-name: event-#{event.id}",
             aria: { hidden: true } do
      safe_join([ tag.b(start.day), tag.i(l(start.to_date, format: '%b')) ])
    end
  end

  def event_countdown(event)
    return t('events.countdown.ended') if event.past?
    return t('events.countdown.ongoing') if event.starts_at <= Time.current

    days = (event.starts_at.in_time_zone.to_date - Time.zone.today).to_i
    case days
    when 0 then t('events.countdown.today')
    when 1 then t('events.countdown.tomorrow')
    else t('events.countdown.in_days', count: days)
    end
  end

  def status_chip(event)
    tag.span t("events.statuses.#{event.display_status}"), class: "chip chip-#{event.display_status}"
  end

  ICONS = {
    events: 'M7 3v3M17 3v3M4 8h16M5 5h14a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V6a1 1 0 0 1 1-1z',
    my_events: 'M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.5-7 10-7 10z',
    reports: 'M5 20V10M12 20V4M19 20v-7',
    menu: 'M4 7h16M4 12h16M4 17h16'
  }.freeze

  def nav_icon(name)
    tag.svg(tag.path(d: ICONS.fetch(name)), viewBox: '0 0 24 24', width: 20, height: 20, fill: 'none',
                                            stroke: 'currentColor', 'stroke-width': 2, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': true)
  end

  def nav_link(label, path, icon: nil, tab: false)
    active = request.path == path || request.path.start_with?("#{path}/")
    link_to path, class: [ (tab ? 'tab' : 'nav-link'), ('active' if active) ], 'aria-current': ('page' if active) do
      safe_join([ (nav_icon(icon) if icon), tag.span(label) ])
    end
  end

  # Header link that toggles the sort column and direction; keeps the other filters.
  def sort_link(column, label)
    current = @sort == column
    dir = current && @dir == 'asc' ? 'desc' : 'asc'
    query = request.query_parameters.except('page').merge('sort' => column, 'dir' => dir)
    mark = if current
             @dir == 'asc' ? ' ▲' : ' ▼'
           else
             ''
           end
    link_to "#{label}#{mark}", "#{request.path}?#{query.to_query}", class: 'sort-link',
                                                                    'aria-sort': (if current
                                                                                    @dir == 'asc' ? 'ascending' : 'descending'
                                                                                  end)
  end

  # Short device name from a browser user agent, e.g. "Android Chrome".
  def device_label(user_agent)
    ua = user_agent.to_s
    os = case ua
         when /Android/ then 'Android'
         when /iPhone|iPad/ then 'iOS'
         when /Windows/ then 'Windows'
         when /Mac OS/ then 'macOS'
         when /Linux/ then 'Linux'
         else t('notifications.show.unknown_device')
         end
    browser = case ua
              when /SamsungBrowser/ then 'Samsung Internet'
              when /Firefox|FxiOS/ then 'Firefox'
              when /Edg/ then 'Edge'
              when /Chrome|CriOS/ then 'Chrome'
              when /Safari/ then 'Safari'
              end
    [ os, browser ].compact.join(' ')
  end

  def broadcast_audience(broadcast)
    return t('broadcasts.new.everyone') if broadcast.everyone?

    parts = []
    parts << t('broadcasts.index.members', count: broadcast.user_ids.size) if broadcast.user_ids.any?
    parts << t('broadcasts.index.devices', count: broadcast.subscription_ids.size) if broadcast.subscription_ids.any?
    parts.to_sentence
  end

  # "0.5.0 (a1b2c3d4, 2026-12-19)": the VERSION file plus the build's git revision and commit date when known.
  def app_version
    version = Rails.application.config.x.version
    return version[:number] unless version[:revision]

    details = [ version[:revision], version[:date] ].compact.join(', ')
    "#{version[:number]} (#{details})"
  end

  def picker_data = { controller: 'picker', picker_no_results_value: t('common.no_results') }

  # Searchable chip picker that submits with the surrounding autosubmit form; name is posted as name[].
  def multi_select(name, label, options, selected)
    select = select_tag("#{name}[]", options_for_select(options, Array(selected).map(&:to_s)), multiple: true, id: nil, placeholder: label,
                                                                                               'aria-label': label,
                                                                                               data: picker_data.merge(action: 'change->autosubmit#change'))
    tag.div(select, class: 'picker-field')
  end

  # Chips for the active filters; each removes its own parameter. Cleared with a full visit so the form resets.
  def filter_chips(filters)
    active = filters.select { |_, (_, value)| value.present? }
    return if active.empty?

    query = request.query_parameters
    chips = active.map do |key, (_, value)|
      link_to "#{value} ×", "#{request.path}?#{query.except(key.to_s, 'page').to_query}", class: 'chip chip-filter',
                                                                                          data: { turbo_frame: '_top' }
    end
    clear = link_to t('common.clear_filters'), request.path, class: 'chip-clear', data: { turbo_frame: '_top' }
    tag.div(safe_join(chips + [ clear ]), class: 'filter-chips')
  end
end
