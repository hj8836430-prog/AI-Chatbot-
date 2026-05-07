# Customer Agent 🤖

An intelligent, AI-powered e-commerce customer support agent built with Ruby on Rails. This system automates common customer service tasks such as order tracking, refund processing, and ticket management, while providing a seamless handoff to human agents when needed.

## 🚀 Features

- **Intent-Driven Interaction**: Analyzes user input to determine goals (e.g., order status, returns, refunds) using an `IntentService`.
- **Secure User Verification**: Implements OTP-based verification via email/phone to protect sensitive order data.
- **RAG-Powered Knowledge**: Uses Retrieval-Augmented Generation (`RagService`) to answer policy questions (like return policies) based on uploaded documents.
- **Tool-Based Execution**: Specialized tools for domain actions:
  - `OrderTool`: Order lookups, status checks, and latest order retrieval.
  - `RefundTool`: Managing and initiating refunds.
  - `TicketTool`: Automated support ticket creation for escalations.
  - `UserTool`: Account and profile management.
- **Context-Aware Memory**: Maintains conversation history and session context using `MemoryService`.
- **Human Handoff**: Automatically creates support tickets and provides contact details when users express frustration or complex needs.
- **Automated Notifications**: Integrated `OrderMailer` for order cancellations, refunds, and ticket alerts.

## 🛠 Architecture

The application follows a service-oriented architecture within Rails:

- **Controllers**: `ChatController` serves as the entry point for chat requests.
- **Services**:
  - `ChatService`: Coordinates the LLM prompt construction and final response generation.
  - `IntentService`: Classifies the user's goal from their message.
  - `DecisionService`: The "brain" that routes intents to specific logic handlers or tools.
  - `RagService`: Handles document embeddings and semantic search for policy queries.
- **Data Model**:
  - `User`, `Product`, `Order`, `OrderItem`, `Ticket`, and `OtpCode`.

## ⚙️ Getting Started

### Prerequisites
- Ruby (check `.ruby-version`)
- PostgreSQL
- Redis (for background jobs/caching)

### Installation
1. **Clone the repository**
2. **Install dependencies**:
   ```bash
   bundle install
   ```
3. **Setup the database**:
   ```bash
   bin/rails db:setup
   ```
   *(This creates the database, loads the schema, and seeds initial data)*
4. **Run migrations** (if adding new features):
   ```bash
   bin/rails db:migrate
   ```

### Running the App
```bash
bin/rails server
```

## 🧪 Testing

Run the full test suite:
```bash
bin/rails test
```

Run a specific test file:
```bash
bin/rails test test/models/user_test.rb
```

## 📂 Project Structure

- `app/services/`: Core business logic and AI orchestration.
- `app/services/tools/`: Domain-specific tools used by the `DecisionService`.
- `app/models/`: Database schemas and associations.
- `app/mailers/`: Email templates for customer notifications.
- `app/lib/data/`: Policy documents and spreadsheets used for RAG.
