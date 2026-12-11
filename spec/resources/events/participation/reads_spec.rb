# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_youth and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_youth.

require "spec_helper"

describe Event::ParticipationResource, type: :resource do
  let(:assigned) { event_participations(:top_leader) }
  let(:canceled) { event_participations(:top_participant) }

  before { canceled.update_columns(state: "canceled", canceled_at: Date.new(2026, 3, 1)) }

  def find(id)
    d.find { |p| p.id == id }
  end

  describe "serialization" do
    it "includes state and canceled_at" do
      render

      expect(find(assigned.id).state).to eq "assigned"
      expect(find(assigned.id).canceled_at).to be_nil
      expect(find(canceled.id).state).to eq "canceled"
      expect(find(canceled.id).canceled_at).to eq "2026-03-01"
    end
  end

  describe "filtering" do
    it "filters by state" do
      params[:filter] = {state: "canceled"}
      render

      expect(d.map(&:id)).to eq [canceled.id]
    end
  end
end
