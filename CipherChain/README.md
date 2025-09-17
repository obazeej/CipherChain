# CipherChain 🕵️‍♂️

A decentralized secret message network built on the Stacks blockchain using Clarity smart contracts. WhisperChain enables secure, time-locked message sharing with built-in encryption, endorsement systems, and agent-based operations.

## 🌟 Features

- **Time-Locked Secrets**: Messages remain encrypted until a specified block height
- **Multiple Cipher Modes**: Support for intel, image, and audio message types
- **Agent System**: Track user statistics and operations across the network
- **Endorsement Mechanism**: Community validation of revealed messages
- **Shadow Messages**: Private messages targeted to specific agents
- **Violation Reporting**: Community-driven security monitoring
- **Network Silence**: Emergency pause functionality for the entire network

## 🏗️ Architecture

### Core Components

#### Secret Messages
Each secret message contains:
- **Agent**: The principal who planted the secret
- **Cipher Key**: Encrypted content (max 256 characters)
- **Decryption Height**: Block height when the message becomes readable
- **Shadow Flag**: Whether the message is targeted to a specific agent
- **Target Agent**: Optional specific recipient for shadow messages
- **Endorsements/Violations**: Community feedback counters
- **Cipher Mode**: Type of content (intel/image/audio)

#### Message Intelligence
Metadata for each secret:
- **Codename**: Human-readable identifier (max 64 characters)
- **Whisper**: The actual secret content (max 256 characters)
- **Inception Height**: When the message was created
- **Last Access**: Most recent interaction timestamp
- **Fragments**: Additional data pieces (up to 5 fragments)

### Data Structures

```clarity
;; Secret message structure
(define-map secret-messages uint {
    agent: principal,
    cipher-key: (string-ascii 256),
    decryption-height: uint,
    is-shadow: bool,
    is-revealed: bool,
    is-destroyed: bool,
    target-agent: (optional principal),
    endorsements: uint,
    violations: uint,
    cipher-mode: (string-ascii 5)
})

;; Message metadata
(define-map message-intel uint {
    codename: (string-ascii 64),
    whisper: (string-ascii 256),
    inception-height: uint,
    last-access: uint,
    fragments: (list 5 (string-ascii 32))
})
```

## 🚀 Usage

### Planting a Secret

```clarity
(contract-call? .whisperchain plant-secret
    "encrypted-message-content"     ;; cipher-key
    "operation-codename"            ;; codename
    "the-actual-secret-message"     ;; whisper
    "intel"                         ;; cipher-mode
    u100                           ;; encryption-time (blocks)
    false                          ;; is-shadow
    none                           ;; target-agent
    (list "frag1" "frag2")         ;; fragments
)
```

### Revealing a Secret

```clarity
(contract-call? .whisperchain reveal-secret u123)
```

### Endorsing a Message

```clarity
(contract-call? .whisperchain endorse-secret u123)
```

### Reporting Violations

```clarity
(contract-call? .whisperchain report-violation u123)
```

## 📋 Public Functions

### Network Management

| Function | Description | Access |
|----------|-------------|---------|
| `toggle-network-silence` | Pause/unpause the entire network | Cipher Master only |

### Message Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `plant-secret` | cipher-key, codename, whisper, cipher-mode, encryption-time, is-shadow, target-agent, fragments | Create a new time-locked secret message |
| `reveal-secret` | secret-id | Decrypt and reveal a secret (after decryption height) |
| `endorse-secret` | secret-id | Endorse a revealed secret message |
| `report-violation` | secret-id | Report a security violation |
| `destroy-secret` | secret-id | Permanently destroy a secret (agent or cipher master only) |
| `get-random-secret` | none | Retrieve a random unrevealed secret |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-secret-details` | secret-id | Full secret details (if decrypted) |
| `get-agent-stats` | agent | Agent operation statistics |
| `get-total-secrets` | none | Total number of secrets in the network |
| `is-secret-endorsed-by-agent` | secret-id, agent | Check if agent endorsed a secret |

## 🛡️ Security Features

### Access Controls
- **Cipher Master**: Special privileges for network management and emergency controls
- **Agent-Based**: Each user tracked as an agent with operation statistics
- **Target Restrictions**: Shadow messages only accessible by intended recipients

### Validation
- **Input Sanitization**: All parameters validated for length and format
- **Time Constraints**: Encryption time bounded between 1 and 52,560 blocks
- **Mode Validation**: Only intel, image, and audio modes supported
- **Self-Interaction Prevention**: Agents cannot whisper to themselves

### Error Handling
The contract includes comprehensive error codes:
- `err-cipher-master-only` (u100): Unauthorized access
- `err-secret-already-revealed` (u101): Secret already decrypted
- `err-secret-still-encrypted` (u102): Secret not yet decryptable
- `err-invalid-secret` (u103): Secret doesn't exist
- `err-network-silenced` (u111): Network is paused
- And more...

## 🔧 Constants & Limits

```clarity
;; Configuration
(define-constant max-codename-length u64)
(define-constant max-whisper-length u256)
(define-constant min-encryption-time u1)
(define-constant max-encryption-time u52560)  ;; ~1 year in blocks

;; Supported cipher modes
(define-constant intel-mode "intel")
(define-constant image-mode "image")
(define-constant audio-mode "audio")
```

## 🎯 Use Cases

### Intelligence Networks
- **Secure Communication**: Time-locked messages for coordinated operations
- **Dead Drops**: Digital equivalent of physical dead drop locations
- **Chain of Command**: Hierarchical message distribution with target agents

### Community Engagement
- **Treasure Hunts**: Gamified secret discovery with endorsement rewards
- **Timed Reveals**: Coordinated announcements and reveals
- **Reputation Systems**: Agent statistics for community trust building

### Creative Applications
- **Storytelling**: Episodic content with time-based reveals
- **Art Projects**: Multimedia content with delayed gratification
- **Educational**: Progressive disclosure learning systems

## 🔍 Agent Statistics

Track your network activity:
- **Secrets Planted**: Number of messages you've created
- **Secrets Revealed**: Number of messages you've successfully decrypted
- **Endorsements Given**: Community participation score

## ⚠️ Important Notes

### Network Silence
When the network is silenced by the cipher master:
- No new secrets can be planted
- No secrets can be revealed
- No endorsements can be made
- All operations return `err-network-silenced`

### Block Height Timing
- Messages become decryptable at the specified block height
- Stacks blockchain produces blocks approximately every 10 minutes
- Plan encryption times accordingly for your use case

### Data Permanence
- Destroyed secrets cannot be recovered
- All operations are recorded on the blockchain
- Agent statistics persist across all interactions

## 🚧 Development

### Testing
Ensure you test with various scenarios:
- Time-locked messages with different encryption periods
- Shadow messages with specific targets
- Network silence functionality
- Error conditions and edge cases

### Deployment
Deploy to Stacks testnet first:
```bash
clarinet deploy --testnet
```

### Integration
The contract can be integrated with:
- Web frontends for user-friendly interfaces
- Mobile apps for agent operations
- Bot systems for automated secret management
