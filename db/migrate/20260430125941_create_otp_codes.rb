class CreateOtpCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :otp_codes do |t|
      t.string :contact
      t.string :code
      t.datetime :expires_at

      t.timestamps
    end
  end
end
