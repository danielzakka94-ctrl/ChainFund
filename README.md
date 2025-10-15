# ChainFund - Smart Supply Chain Finance 💰

## Overview

ChainFund is a decentralized supply chain finance platform that provides transparent funding solutions for suppliers, buyers, and financiers. The system automates invoice factoring, provides milestone-based payments, and ensures secure escrow services for supply chain transactions.

## System Components

### 1. Supply Chain Finance Contract (`supply-chain-finance.clar`)
- **Purpose**: Main contract for invoice factoring and supply chain financing
- **Features**:
  - Invoice registration and verification
  - Financing request management
  - Interest rate calculations
  - Payment history tracking
  - Supplier and buyer management

### 2. Payment Escrow Contract (`payment-escrow.clar`)
- **Purpose**: Secure escrow and milestone-based payment system
- **Features**:
  - Multi-party escrow agreements
  - Milestone-based payment releases
  - Dispute resolution mechanisms
  - Automated payment processing
  - Collateral management

## Key Features

### Invoice Factoring
- **Invoice Registration**: Suppliers can register verified invoices for financing
- **Financing Requests**: Request immediate funding against future receivables
- **Interest Calculation**: Transparent interest rates based on risk assessment
- **Payment Tracking**: Monitor payment status and history

### Supply Chain Finance
- **Multi-Party Agreements**: Support for suppliers, buyers, and financiers
- **Risk Assessment**: Automated creditworthiness evaluation
- **Transparent Pricing**: Clear fee structures and interest rates
- **Payment Terms**: Flexible payment schedules and terms

### Escrow Services
- **Secure Holdings**: Safe custody of funds until conditions are met
- **Milestone Payments**: Release payments based on delivery milestones
- **Dispute Resolution**: Built-in arbitration mechanisms
- **Automated Releases**: Smart contract-based payment automation

## Smart Contract Architecture

### Data Structures
- **Invoices**: Store invoice details, amounts, and verification status
- **Financing Requests**: Track funding requests and terms
- **Escrow Agreements**: Manage multi-party payment arrangements
- **Payment Milestones**: Define delivery and payment conditions
- **User Profiles**: Maintain supplier and buyer profiles with credit ratings

### Key Functions
- `register-invoice`: Submit invoices for financing consideration
- `request-financing`: Apply for immediate funding against invoices
- `create-escrow`: Set up multi-party payment agreements
- `release-milestone`: Trigger milestone-based payments
- `resolve-dispute`: Handle payment disputes and arbitration

## Business Use Cases

### 1. Invoice Factoring
- Suppliers submit verified invoices
- Request immediate funding (typically 80-90% of invoice value)
- Receive funds immediately while awaiting buyer payment
- Pay interest on advanced funds

### 2. Purchase Order Financing
- Buyers create purchase orders with payment terms
- Suppliers request financing to fulfill orders
- Funds released based on delivery milestones
- Final settlement upon order completion

### 3. Supply Chain Escrow
- Multi-party agreements for complex transactions
- Funds held in escrow until delivery conditions met
- Automated release upon milestone completion
- Dispute resolution for complex cases

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for transaction signing
- Understanding of supply chain finance concepts

### Installation
```bash
git clone <repository-url>
cd ChainFund
clarinet check
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## Usage Examples

### Registering an Invoice
1. Call `register-invoice` with invoice details
2. Provide buyer information and payment terms
3. Submit supporting documentation hash
4. Invoice becomes available for financing

### Requesting Financing
1. Select registered invoice for financing
2. Specify financing amount and terms
3. Submit financing request
4. Receive funds upon approval

### Creating Escrow Agreement
1. Define parties and payment terms
2. Set delivery milestones and conditions
3. Deposit funds into escrow
4. Track milestone completion

## Financial Parameters

### Interest Rates
- **Low Risk**: 5-8% annual rate
- **Medium Risk**: 8-12% annual rate
- **High Risk**: 12-18% annual rate

### Financing Terms
- **Advance Rate**: Up to 90% of invoice value
- **Financing Period**: 30-90 days typical
- **Processing Fee**: 0.5-2% of financed amount

### Escrow Fees
- **Setup Fee**: 0.1% of escrow amount
- **Management Fee**: 0.05% per month
- **Dispute Resolution**: 1% of disputed amount

## Risk Management

### Credit Assessment
- Historical payment behavior
- Business relationship duration
- Industry risk factors
- Financial health indicators

### Collateral Requirements
- Invoice verification
- Buyer credit rating
- Delivery confirmation
- Insurance coverage

### Dispute Resolution
- Automated arbitration process
- Evidence submission system
- Multi-party voting mechanism
- Final settlement enforcement

## Development Status

This is a production-ready implementation featuring:
- Comprehensive invoice factoring system
- Secure escrow and milestone payments
- Automated risk assessment
- Transparent fee calculations
- Dispute resolution mechanisms

## Security Features

- Multi-signature requirements for large transactions
- Time-locked payment releases
- Collateral management
- Fraud detection algorithms
- Audit trail maintenance

## Contributing

We welcome contributions to improve ChainFund:
- Smart contract enhancements
- Security audits and testing
- Documentation improvements
- Integration with external systems

## License

MIT License - See LICENSE file for details

## Contact

For questions or business inquiries, please reach out to the ChainFund team.

---

*Revolutionizing supply chain finance through blockchain transparency and automation.* 🔗💼