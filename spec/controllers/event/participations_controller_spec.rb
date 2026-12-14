#  Copyright (c) 2012-2015, Pfadibewegung Schweiz. This file is part of
#  hitobito_youth and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_youth.

require "spec_helper"

describe Event::ParticipationsController do
  let(:group) { course.groups.first }
  let(:course) { Fabricate(:youth_course, groups: [groups(:top_layer)]) }
  let(:participation) { assigns(:participation).reload }
  let(:applied_participation) do
    Fabricate(:youth_participation,
      event: course,
      application: Fabricate(:youth_application, priority_1: course))
  end

  context "without current user" do
    let(:user) { people(:bottom_member) }

    it "GET#new redirects to login page" do
      get :new, params: {group_id: group.id, event_id: course.id, event_participation: {person_id: user.id}}
      expect(response).to redirect_to(new_person_session_path)
    end
  end

  context "with a member without any role in the event" do
    before { sign_in(people(:bottom_member)) }

    let(:participation) { applied_participation }

    it "does not cancel the participation of someone else" do
      expect do
        put :cancel,
          params: {
            group_id: group.id,
            event_id: course.id,
            id: participation.id,
            event_participation: {canceled_at: Time.zone.today}
          }
      end.to raise_error(CanCan::AccessDenied)
      expect(participation.reload.state).to eq "applied"
      expect(participation.canceled_at).to be_nil
    end

    %i[reject absent attend assign].each do |action|
      it "does not #{action} the participation of someone else" do
        expect do
          put action, params: {group_id: group.id, event_id: course.id, id: participation.id}
        end.to raise_error(CanCan::AccessDenied)
        expect(participation.reload.state).to eq "applied"
      end
    end
  end

  context "with current user" do
    before { sign_in(people(:top_leader)) }

    context "GET#index" do
      it "does not include tentative participants" do
        Fabricate(:event_participation,
          event: course,
          state: "applied",
          participant: people(:bottom_member),
          active: true)
        get :index, params: {group_id: group.id, event_id: course.id}
        expect(assigns(:participations)).to be_empty
      end

      it "exports csv files" do
        expect do
          get :index, params: {group_id: group, event_id: course.id}, format: :csv
          expect(flash[:notice]).to include(
            "Export wird im Hintergrund gestartet und kann nach Fertigstellung " \
            'auf der Übersicht "Exporte und Aufgaben"'
          )
        end.to change(Delayed::Job, :count).by(1)
      end
    end

    context "POST#create" do
      let(:pending_dj_handlers) { Delayed::Job.all.pluck(:handler) }
      let(:user) { people(:bottom_member) }

      it "sets participation state to applied" do
        post :create,
          params: {
            group_id: group.id,
            event_id: course.id,
            event_participation: {person_id: people(:top_leader).id}
          }
        expect(participation.state).to eq "applied"

        expect(course.reload.applicant_count).to eq 1
        expect(course.teamer_count).to eq 0
        expect(course.participant_count).to eq 0
      end

      it "sets participation state to assigned when created by organisator" do
        post :create,
          params: {
            group_id: group.id,
            event_id: course.id,
            event_participation: {person_id: people(:bottom_member).id}
          }
        expect(participation.state).to eq "assigned"

        expect(course.reload.applicant_count).to eq 1
        expect(course.teamer_count).to eq 0
        expect(course.participant_count).to eq 1
      end
    end

    context "participation without application" do
      let(:participation) { Fabricate(:youth_participation, event: course, state: "assigned") }

      it "PUT cancel lets a layer admin cancel it" do
        put :cancel,
          params: {
            group_id: group.id,
            event_id: course.id,
            id: participation.id,
            event_participation: {canceled_at: Time.zone.today}
          }
        expect(participation.reload.state).to eq "canceled"
      end
    end

    context "state changes" do
      let(:participation) { applied_participation }

      context "PUT cancel" do
        it "cancels participation" do
          put :cancel,
            params: {
              group_id: group.id,
              event_id: course.id,
              id: participation.id,
              event_participation: {canceled_at: Date.today}
            }
          expect(flash[:notice]).to be_present
          participation.reload
          expect(participation.canceled_at).to eq Date.today
          expect(participation.state).to eq "canceled"
          expect(participation.active).to eq false

          expect(course.reload.applicant_count).to eq 0
          expect(course.teamer_count).to eq 0
          expect(course.participant_count).to eq 0
        end

        it "refreshes participation count" do
          Event::Course::Role::Participant.create!(participation: participation)
          participation.update!(state: :assigned)
          course.refresh_participant_counts!
          expect do
            put :cancel,
              params: {
                group_id: group.id,
                event_id: course.id,
                id: participation.id,
                event_participation: {canceled_at: Date.today}
              }
          end.to change { course.reload.participant_count }.by(-1)
        end

        it "requires canceled_at date" do
          put :cancel,
            params: {
              group_id: group.id,
              event_id: course.id,
              id: participation.id,
              event_participation: {canceled_at: " "}
            }
          expect(flash[:alert]).to be_present
          participation.reload
          expect(participation.canceled_at).to eq nil
        end
      end

      context "PUT reject" do
        it "rejects participation" do
          put :reject,
            params: {
              group_id: group.id,
              event_id: course.id,
              id: participation.id
            }
          participation.reload
          expect(participation.state).to eq "rejected"
          expect(participation.active).to eq false
        end
      end

      it "PUT attend sets participation state to attended" do
        put :attend,
          params: {
            group_id: group.id,
            event_id: course.id,
            id: participation.id
          }
        participation.reload
        expect(participation.active).to be true
        expect(participation.state).to eq "attended"
      end

      it "PUT absent sets participation state to abset" do
        put :absent,
          params: {
            group_id: group.id,
            event_id: course.id,
            id: participation.id
          }
        participation.reload
        expect(participation.active).to be false
        expect(participation.state).to eq "absent"
      end

      it "PUT assign sets participation state to abset" do
        put :assign,
          params: {
            group_id: group.id,
            event_id: course.id,
            id: participation.id
          }
        participation.reload
        expect(participation.active).to be true
        expect(participation.state).to eq "assigned"
      end
    end
  end
end
