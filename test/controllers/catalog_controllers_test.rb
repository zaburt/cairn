require 'test_helper'

class CatalogControllersTest < ActionDispatch::IntegrationTest
  test 'manager creates and edits event types' do
    sign_in_as users(:manager)
    assert_difference 'EventType.count', 1 do
      post event_types_path, params: { event_type: { name: 'Talk' } }
    end
    patch event_type_path(EventType.find_by!(name: 'Talk')), params: { event_type: { name: 'Lecture' } }
    assert EventType.exists?(name: 'Lecture')
  end

  test 'event type in use is not deleted' do
    sign_in_as users(:manager)
    assert_no_difference 'EventType.count' do
      delete event_type_path(event_types(:day_trip))
    end
    assert_redirected_to event_types_path
    assert_equal I18n.t('event_types.in_use'), flash[:alert]
  end

  test 'unused event type can be deleted' do
    events(:draft).destroy
    sign_in_as users(:manager)
    assert_difference 'EventType.count', -1 do
      delete event_type_path(event_types(:camp))
    end
  end

  test 'manager manages labels, creator recorded' do
    sign_in_as users(:manager)
    post labels_path, params: { label: { name: 'Night', color: '#ffffff', background_color: '#000000' } }
    assert_equal users(:manager), Label.find_by!(name: 'Night').user
    assert_difference 'Label.count', -1 do
      delete label_path(Label.find_by!(name: 'Night'))
    end
  end

  test 'manager manages boarding stops and a stop in use is kept' do
    sign_in_as users(:manager)
    assert_difference 'Stop.count', 1 do
      post stops_path, params: { stop: { name: 'Kızılay' } }
    end
    stop = Stop.find_by!(name: 'Kızılay')
    add_stop(events(:upcoming), 'Kızılay')
    assert_no_difference 'Stop.count' do
      delete stop_path(stop)
    end
    assert_equal I18n.t('stops.in_use'), flash[:alert]
    get stops_path
    assert_select '.chip', text: 'Kızılay'
  end

  test 'member cannot manage boarding stops' do
    sign_in_as users(:member)
    assert_no_difference 'Stop.count' do
      post stops_path, params: { stop: { name: 'Nope' } }
    end
  end

  test 'member cannot manage event types or labels' do
    sign_in_as users(:member)
    assert_no_difference [ 'EventType.count', 'Label.count' ] do
      post event_types_path, params: { event_type: { name: 'Nope' } }
      post labels_path, params: { label: { name: 'Nope', color: '#ffffff', background_color: '#000000' } }
    end
    get new_label_path
    assert_redirected_to root_url
  end
end
