class Ticket < ApplicationRecord
  belongs_to :user
  belongs_to :order
  belongs_to :user
  belongs_to :order, optional: true
end
