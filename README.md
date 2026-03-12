
CropEye is a decentralized crop yield oracle smart contract built on the Stacks blockchain using Clarity. The system aggregates and verifies harvest data from multiple sources, providing reliable agricultural yield information for DeFi applications, insurance protocols, and agricultural market analysis.

## Features

- **Verified Data Sources**: Register and manage trusted agricultural data providers
- **Crop Yield Recording**: Submit and store detailed harvest data with location and timing
- **Data Validation**: Multi-source verification system to ensure data integrity
- **Price Oracle Integration**: Track market prices alongside yield data
- **Historical Analytics**: Query historical yield patterns and trends
- **Reputation System**: Rate and track data source reliability
- **Access Control**: Admin functions for system management

## Smart Contract Architecture

### Core Data Structures

- **Crop Records**: Stores individual harvest reports with yield, location, and metadata
- **Data Sources**: Maintains registry of verified agricultural data providers
- **Price Data**: Tracks commodity prices correlated with yield data
- **Validation Records**: Multi-source verification for data integrity

### Key Functions

1. **Data Source Management**
   - Register new data sources
   - Update source reputation
   - Deactivate unreliable sources

2. **Yield Data Recording**
   - Submit crop yield reports
   - Validate data through multiple sources
   - Store historical records

3. **Oracle Queries**
   - Retrieve latest yield data
   - Query historical trends
   - Get aggregated regional data

4. **Price Integration**
   - Update commodity prices
   - Calculate yield-price correlations
   - Historical price tracking

## Usage

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
git clone <repository-url>
cd CropEye
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Contract Interface

### Public Functions

- `register-data-source(source-info)` - Register a new data provider
- `submit-yield-data(crop-data)` - Submit harvest information
- `validate-data(record-id, validator)` - Verify submitted data
- `update-price-data(commodity, price)` - Update market prices
- `get-yield-data(crop-type, location, period)` - Query yield information
- `get-aggregated-data(region, timeframe)` - Get regional analytics

### Read-Only Functions

- `get-data-source-info(source-id)` - Retrieve data source details
- `get-latest-yields(crop-type)` - Get most recent yield data
- `get-historical-average(crop-type, location)` - Calculate historical averages
- `get-price-history(commodity, period)` - Retrieve price trends

## Data Sources

The oracle accepts data from various verified sources:
- Agricultural cooperatives
- Government agricultural departments
- Certified farming organizations
- IoT sensor networks
- Satellite imagery providers

## Security Features

- Multi-signature validation for critical updates
- Reputation-based source weighting
- Outlier detection and flagging
- Administrative emergency controls
- Time-locked data submissions

## Roadmap

- [ ] Integration with major agricultural APIs
- [ ] Weather data correlation
- [ ] Machine learning yield predictions
- [ ] Cross-chain oracle bridges
- [ ] Mobile data submission app

## Contributing

Please read CONTRIBUTING.md for details on our code of conduct and the process for submitting pull requests.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions and support, please open an issue in the repository or contact the development team.