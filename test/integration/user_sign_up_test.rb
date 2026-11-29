# frozen_string_literal: true

require 'test_helper'

class UserSignUpTest < ActionDispatch::IntegrationTest
  test 'signing up again after a password confirmation mismatch does not redirect to a missing page' do
    sign_up_page = 'http://www.example.com/fr/users/sign_up'
    params = { user: { username: 'newcomer', email: 'newcomer@example.com',
                       password: 'password123', password_confirmation: 'other-password' } }

    post '/fr/users', params: params, headers: { 'Referer' => sign_up_page }
    assert_response :unprocessable_entity

    # The form is now displayed at /fr/users, which becomes the referer of the second submission.
    params[:user][:password_confirmation] = 'password123'
    assert_difference -> { User.count }, 1 do
      post '/fr/users', params: params, headers: { 'Referer' => 'http://www.example.com/fr/users' }
    end
    assert_response :redirect
    assert_not_equal '/fr/users', URI(response.location).path

    follow_redirect! while response.redirect?
    assert_response :success
  end
end
