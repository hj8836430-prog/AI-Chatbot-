# app/services/tools/user_tool.rb
class UserTool
  def self.find_user(user_id)
    User.find_by(id: user_id)
  end
end
