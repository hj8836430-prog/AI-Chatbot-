class ValidationService
  EMAIL_REGEX = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/
  # Simplified phone regex: supports + prefix, 7-15 digits, optional spaces/hyphens
  PHONE_REGEX = /^(?:\+91[\-\s]?|0)?[789]\d{9}$/

  def self.validate_identity(message)
    email = extract_email(message)
    phone = extract_phone(message)

    if email
      return { status: :invalid_format, type: :email, message: "Please enter a correct email address format." } unless email.match?(EMAIL_REGEX)

      user = User.find_by(email: email)
      return { status: :not_found, type: :email, message: "No user exists for the entered email. Please enter the correct one." } unless user

      return { status: :success, type: :email, value: email, user: user }
    end

    if phone
      return { status: :invalid_format, type: :phone, message: "Please enter a correct phone number format." } unless phone.match?(PHONE_REGEX)

      user = User.find_by(phone: phone)
      return { status: :not_found, type: :phone, message: "No user exists for the entered phone number. Please enter the correct one." } unless user

      return { status: :success, type: :phone, value: phone, user: user }
    end

    { status: :no_identity_found }
  end

  private

  def self.extract_email(message)
    # Simple extraction: look for something that looks like an email
    message.scan(/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/).first
  end

  def self.extract_phone(message)
    # Look for sequences of numbers that might be a phone number (ignoring short numbers)
    # This is a naive extraction; in production, one might use a more robust library
    message.scan(/\+?[\d\s-]{7,20}/).map { |p| p.strip }.find { |p| p.length >= 7 }
  end
end
