class CredentialExtractor
  EMAIL_REGEX = /\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/i
  PHONE_REGEX = /\b\d{10}\b/

  def self.extract_contact(message)
    email = message.match(EMAIL_REGEX)&.[](0)
    phone = message.match(PHONE_REGEX)&.[](0)

    email || phone
  end

  def self.extract_otp(message)
    message.match(/\b\d{4,6}\b/)&.[](0)
  end
end
