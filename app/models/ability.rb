class Ability
  include CanCan::Ability

  def initialize(user)
    return unless user&.active?

    alias_action :activate, to: :deactivate

    send(:"#{user.role}_rules", user)
    can [ :read, :update, :view_private ], User, id: user.id
    can :read, DuesEntry, user_id: user.id
  end

  private
    def root_rules(_user)
      can :manage, :all # includes :send on :broadcasts
    end

    def manager_rules(_user)
      can :list, User
      can :manage, [ Event, EventType, Label, Stop, EventParticipation, DuesEntry ]
      can :read, :reports
      cannot :destroy, Event
      can [ :read, :view_private, :update, :deactivate, :reset_password ], User, role: %w[manager member guest]
      can :create, User, role: %w[manager member guest]
    end

    def member_rules(user)
      can :list_participants, Event
      read_catalog
      own_participations(user)
    end

    def guest_rules(user)
      read_catalog
      own_participations(user)
    end

    def own_participations(user)
      can [ :read, :create, :cancel ], EventParticipation, user_id: user.id
    end

    def read_catalog
      can :read, Event, status: %w[published cancelled]
      can :read, [ EventType, Label, Stop ]
    end
end
