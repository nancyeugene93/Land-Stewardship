# Decentralized Community Land Trust Smart Contract

## Overview

This smart contract implements a blockchain-based collective land ownership and governance platform. It enables tokenized share ownership, democratic proposal voting, and transparent land allocation management. Members acquire shares to gain voting power and apply for land usage rights within the trust.

## Core Features

### Share Ownership System
- Members purchase shares representing fractional ownership in the land trust
- Shares confer proportional voting power in governance decisions
- Maximum supply capped at 1,000,000 shares
- Shares are transferable between members

### Land Parcel Management
- Registry of land parcels with detailed property information
- Each parcel tracks location, size, use type, and occupancy status
- Admin-controlled parcel registration process
- Members can request usage rights for available parcels

### Democratic Governance
- Proposal creation system for community decision-making
- Voting weighted by share ownership
- Minimum share requirement of 100 shares for governance participation
- Standard voting period of 144 blocks per proposal

## Contract Constants

### Access Control
- `admin-principal`: Contract deployer with administrative privileges
- `min-shares-for-governance`: 100 shares required for proposals and land requests

### System Parameters
- `proposal-voting-duration`: 144 blocks (approximately 24 hours)
- `max-share-supply`: 1,000,000 total shares available

## Error Codes

### Access Control Errors
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks required permissions
- `ERR-MINIMUM-SHARES-NOT-MET (u109)`: Insufficient shares for governance actions

### Operation Validation Errors
- `ERR-INSUFFICIENT-BALANCE (u101)`: Insufficient shares for transfer
- `ERR-INVALID-AMOUNT (u107)`: Invalid quantity specified
- `ERR-INVALID-TIME-PERIOD (u111)`: Invalid duration parameter
- `ERR-INVALID-PARAMETERS (u112)`: Invalid input parameters
- `ERR-OPERATION-FAILED (u108)`: Operation could not complete

### Resource Lookup Errors
- `ERR-PARCEL-NOT-FOUND (u102)`: Parcel does not exist
- `ERR-PROPOSAL-NOT-FOUND (u104)`: Proposal does not exist

### State Conflict Errors
- `ERR-PARCEL-ALREADY-REGISTERED (u103)`: Parcel ID already in use
- `ERR-PARCEL-IN-USE (u110)`: Parcel currently occupied
- `ERR-VOTING-PERIOD-ENDED (u105)`: Proposal voting has closed
- `ERR-DUPLICATE-VOTE (u106)`: Member already voted on proposal

## Public Functions

### Share Management

#### purchase-shares
```clarity
(purchase-shares (share-count uint))
```
Enables members to acquire ownership shares in the land trust. Each share grants one unit of voting power.

**Parameters:**
- `share-count`: Number of shares to purchase

**Returns:** Quantity of shares acquired

**Requirements:**
- Share count must be greater than zero
- Total supply cannot exceed maximum cap

#### transfer-shares
```clarity
(transfer-shares (recipient principal) (share-count uint))
```
Transfers shares between trust members, including associated voting power.

**Parameters:**
- `recipient`: Address receiving the shares
- `share-count`: Number of shares to transfer

**Returns:** Success confirmation

**Requirements:**
- Recipient must be valid principal
- Sender must have sufficient share balance
- Cannot transfer to self

### Land Parcel Operations

#### add-land-parcel
```clarity
(add-land-parcel (location-desc (string-ascii 100)) (size uint) (category (string-ascii 50)))
```
Registers a new land parcel into the trust's registry. Admin-only function.

**Parameters:**
- `location-desc`: Geographic location description (1-100 characters)
- `size`: Parcel area in square meters
- `category`: Designated use category (1-50 characters)

**Returns:** Unique parcel identifier

**Requirements:**
- Caller must be admin
- All parameters must meet validation requirements

#### request-land-usage
```clarity
(request-land-usage (parcel-id uint) (duration uint) (intended-use (string-ascii 200)))
```
Submits a request to use a specific land parcel for a defined period.

**Parameters:**
- `parcel-id`: Identifier of the requested parcel
- `duration`: Requested usage period in blocks
- `intended-use`: Description of planned usage (1-200 characters)

**Returns:** Submission confirmation

**Requirements:**
- Requester must own at least 100 shares
- Parcel must be available (not occupied)
- Duration must be greater than zero

#### approve-land-request
```clarity
(approve-land-request (parcel-id uint) (requester principal))
```
Approves a pending land usage request and assigns parcel to requester. Admin-only function.

**Parameters:**
- `parcel-id`: Identifier of the parcel
- `requester`: Address of the requesting member

**Returns:** Approval confirmation

**Requirements:**
- Caller must be admin
- Request must exist
- Parcel must be available

#### release-parcel
```clarity
(release-parcel (parcel-id uint))
```
Releases a parcel back to the available pool. Can be called by current occupant or admin.

**Parameters:**
- `parcel-id`: Identifier of the parcel to release

**Returns:** Release confirmation

**Requirements:**
- Caller must be current occupant or admin
- Parcel must be currently occupied

### Governance Operations

#### create-proposal
```clarity
(create-proposal (proposal-title (string-ascii 100)) (proposal-desc (string-ascii 500)))
```
Creates a new governance proposal for community voting.

**Parameters:**
- `proposal-title`: Brief title for the proposal (1-100 characters)
- `proposal-desc`: Detailed description (1-500 characters)

**Returns:** Unique proposal identifier

**Requirements:**
- Governance must be enabled
- Proposer must own at least 100 shares
- Title and description must meet validation requirements

#### vote-on-proposal
```clarity
(vote-on-proposal (proposal-id uint) (vote-for bool))
```
Records a member's vote on an active proposal with voting power weighted by share ownership.

**Parameters:**
- `proposal-id`: Identifier of the proposal
- `vote-for`: true to support, false to oppose

**Returns:** Vote recording confirmation

**Requirements:**
- Voter must own at least 100 shares
- Voting period must be active
- Member cannot vote twice on same proposal

#### toggle-governance
```clarity
(toggle-governance)
```
Enables or disables the governance system. Admin-only function.

**Returns:** New governance status

**Requirements:**
- Caller must be admin

## Read-Only Functions

### get-share-balance
```clarity
(get-share-balance (member principal))
```
Returns the number of shares owned by a specific member.

### get-voting-power
```clarity
(get-voting-power (member principal))
```
Returns the voting power of a specific member.

### get-parcel-info
```clarity
(get-parcel-info (parcel-id uint))
```
Returns complete information for a land parcel including occupancy status.

### get-proposal-info
```clarity
(get-proposal-info (proposal-id uint))
```
Returns complete information for a proposal including vote counts.

### has-voted
```clarity
(has-voted (proposal-id uint) (member principal))
```
Checks if a member has voted on a specific proposal.

### get-usage-request
```clarity
(get-usage-request (parcel-id uint) (requester principal))
```
Returns usage request details and approval status.

### get-total-shares
```clarity
(get-total-shares)
```
Returns the total number of shares currently issued.

### get-available-shares
```clarity
(get-available-shares)
```
Returns the number of shares still available for purchase.

### is-parcel-available
```clarity
(is-parcel-available (parcel-id uint))
```
Checks if a parcel is available for usage requests.

## Data Structures

### Parcel Record
```clarity
{
    location: (string-ascii 100),
    area-sqm: uint,
    use-type: (string-ascii 50),
    is-occupied: bool,
    occupant: (optional principal),
    lease-end-height: (optional uint)
}
```

### Proposal Record
```clarity
{
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposer: principal,
    votes-for: uint,
    votes-against: uint,
    created-at-height: uint,
    deadline-height: uint,
    executed: bool
}
```

### Usage Request Record
```clarity
{
    requested-at-height: uint,
    duration-blocks: uint,
    purpose: (string-ascii 200),
    approved: bool
}
```

## Usage Examples

### Becoming a Member
1. Call `purchase-shares` with desired share quantity
2. Shares grant voting power and eligibility for land usage
3. Minimum 100 shares required for governance participation

### Requesting Land Usage
1. Ensure you own at least 100 shares
2. Identify available parcel using `is-parcel-available`
3. Submit request with `request-land-usage`
4. Wait for admin approval via `approve-land-request`

### Participating in Governance
1. Own at least 100 shares
2. Create proposals using `create-proposal`
3. Vote on active proposals with `vote-on-proposal`
4. Voting power equals share balance

### Releasing Land
1. Current occupant calls `release-parcel` when done
2. Alternatively, admin can force release if needed
3. Parcel becomes available for new requests