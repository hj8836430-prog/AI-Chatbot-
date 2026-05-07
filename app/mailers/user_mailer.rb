class UserMailer < ApplicationMailer
  def otp_email(email, code)
    @code = code

    mail(
      to: email,
      subject: "Your OTP Code"
    )
  end
end
