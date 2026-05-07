Rails.application.routes.draw do
  root "chat#index"
  post "/chat", to: "chat#create"
  get "/chat/history", to: "chat#history"
  post "/chat/clear", to: "chat#clear"
end
