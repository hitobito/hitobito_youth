# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_youth and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_youth.

module Youth
  module Event
    module ParticipationResource
      extend ActiveSupport::Concern

      included do
        with_options writable: false do
          attribute :state, :string
          attribute :canceled_at, :date
        end
      end
    end
  end
end
