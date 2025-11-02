# Ambition-to-Routine-Transpiler

A smart contract system that compiles lofty goals into tiny daily habits with sensible retries, built on the Stacks blockchain using Clarity.

## Overview

The Ambition-to-Routine-Transpiler is a decentralized system designed to help users transform abstract ambitions into executable daily routines. By leveraging blockchain technology, the system ensures transparency, immutability, and accountability in habit formation and goal achievement.

## Core Concepts

### Problem Statement

Many people struggle with:
- Converting abstract goals into actionable steps
- Maintaining motivation during the initial phases of habit formation
- Tracking progress consistently
- Recovering from setbacks without losing momentum

### Solution

This smart contract system provides:
1. **Habit Bytecode Generation**: Breaks down abstract aims into micro-steps
2. **Motivation Cold-Start Solver**: Bootstraps action when willpower is low
3. **Retry Mechanisms**: Built-in failure recovery with intelligent backoff
4. **Progress Tracking**: Immutable on-chain records of habit completion

## Smart Contracts

### 1. habit-bytecode-generator

Translates abstract aims into executable micro-steps.

**Features:**
- Goal registration and decomposition
- Micro-step creation and scheduling
- Progress tracking per step
- Completion verification
- Reward distribution

**Key Functions:**
- `register-goal`: Create a new goal with metadata
- `generate-micro-steps`: Break down goal into daily actions
- `record-completion`: Mark a micro-step as completed
- `get-progress`: Query current progress on a goal
- `update-goal-status`: Modify goal parameters

### 2. motivation-cold-start-solver

Bootstraps action when willpower latency is high.

**Features:**
- Motivation state tracking
- Cold-start detection
- Intervention triggers
- Streak management
- Recovery protocols

**Key Functions:**
- `check-motivation-level`: Assess current motivation state
- `trigger-cold-start`: Activate intervention mechanism
- `record-action`: Log an action taken
- `calculate-streak`: Determine current streak
- `apply-recovery`: Execute recovery protocol

## Architecture

```
┌─────────────────────────────────────────┐
│   User Interface / Application Layer    │
└─────────────────┬───────────────────────┘
                  │
      ┌───────────┴───────────┐
      │                       │
┌─────▼─────────────┐  ┌─────▼──────────────────┐
│ habit-bytecode-   │  │ motivation-cold-start- │
│ generator.clar    │  │ solver.clar            │
└───────────────────┘  └────────────────────────┘
```

## Data Models

### Goal Structure
- Goal ID (unique identifier)
- Owner (principal)
- Title (string-utf8)
- Description (string-utf8)
- Target completion date
- Micro-steps count
- Completed steps count
- Status (active/completed/paused)

### Micro-Step Structure
- Step ID
- Goal ID reference
- Description
- Scheduled date
- Completion status
- Difficulty level

### Motivation State
- User principal
- Current streak
- Last action timestamp
- Motivation score
- Cold-start threshold
- Recovery mode active

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Installation

```bash
# Clone the repository
git clone https://github.com/mubarakabdullahi7043238-ui/Ambition-to-Routine-Transpiler.git

# Navigate to project directory
cd Ambition-to-Routine-Transpiler

# Install dependencies
npm install
```

### Testing

```bash
# Check contract syntax
clarinet check

# Run all tests
npm test

# Run specific contract tests
clarinet test tests/habit-bytecode-generator_test.ts
clarinet test tests/motivation-cold-start-solver_test.ts
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### Registering a Goal

```clarity
(contract-call? .habit-bytecode-generator register-goal
  u"Learn Spanish"
  u"Achieve conversational fluency in Spanish within 90 days"
  u90
)
```

### Generating Micro-Steps

```clarity
(contract-call? .habit-bytecode-generator generate-micro-steps
  u1  ;; goal-id
  (list
    {description: u"Study 10 new vocabulary words", difficulty: u1}
    {description: u"Practice pronunciation for 15 minutes", difficulty: u2}
    {description: u"Complete one grammar exercise", difficulty: u1}
  )
)
```

### Recording Completion

```clarity
(contract-call? .habit-bytecode-generator record-completion
  u1  ;; goal-id
  u1  ;; step-id
)
```

### Checking Motivation

```clarity
(contract-call? .motivation-cold-start-solver check-motivation-level
  tx-sender
)
```

## Technical Details

### Clarity Version
- Clarity 2.0

### Contract Standards
- No trait implementations
- No cross-contract calls between project contracts
- Self-contained logic per contract

### Security Considerations
- Owner-only modifications for sensitive operations
- Input validation on all public functions
- Safe arithmetic operations with overflow protection
- Principal verification for authorization

## Development Workflow

1. **Main Branch**: Contains stable releases and initialization files
2. **Development Branch**: Active development and new features
3. **Pull Requests**: All changes merged via PR review

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

MIT License - see LICENSE file for details

## Roadmap

- [ ] Add gamification elements
- [ ] Implement social accountability features
- [ ] Create mobile application interface
- [ ] Add analytics dashboard
- [ ] Integrate with calendar APIs
- [ ] Build community challenges

## Support

For questions and support:
- Open an issue on GitHub
- Contact: mubarakabdullahi7043238-ui@users.noreply.github.com

## Acknowledgments

Built with [Clarinet](https://github.com/hirosystems/clarinet) and the Stacks blockchain ecosystem.

---

**Note**: This project is under active development. Use in production at your own risk.
