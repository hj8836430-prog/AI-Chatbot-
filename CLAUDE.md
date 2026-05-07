# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build and Test Commands
- Install dependencies: `bundle install`
- Run all tests: `bin/rails test`
- Run a specific test file: `bin/rails test test/models/user_test.rb`
- Run a specific test line: `bin/rails test test/models/user_test.rb:15`
- Run database migrations: `bin/rails db:migrate`
- Setup database: `bin/rails db:setup` (creates db, loads schema, seeds)

## Architecture and Structure
The application is a Ruby on Rails project acting as a customer agent.

### Core Logic Flow
- **Controllers**: `ChatController` handles incoming chat requests.
- **Services**:
  - `ChatService`: Coordinates the chat interaction flow.
  - `IntentService`: Analyzes user input to determine the goal.
  - `DecisionService`: Decides which tool to call based on the intent.
- **Tools**: Located in `app/services/tools/`, these handle specific domain actions:
  - `UserTool`: User profile and account management.
  - `OrderTool`: Order lookup and status.
  - `TicketTool`: Ticket creation and management.
  - `RefundTool`: Processing refunds.

### Data Model
- `User`: Account and profile information.
- `Product`: Catalog of items.
- `Order`: Purchase records.
- `OrderItem`: Link between orders and products.
- `Ticket`: Customer support requests.

## Development Guidelines
- Follow standard Rails conventions for controllers, models, and services.
- New tool implementations should be added to `app/services/tools/` and registered in the `DecisionService`.
- Business logic should reside in Services rather than Controllers or Models.
