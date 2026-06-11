# NFT Marketplace (ERC721 and ERC1155)

A minimal, gas-conscious on-chain NFT marketplace built with Solidity and Foundry, supporting ERC721 and ERC1155 listings paid in ETH or any ERC20 token.

![Solidity](https://img.shields.io/badge/Solidity-0.8.x-363636?logo=solidity&logoColor=white)
![Foundry](https://img.shields.io/badge/Built%20with-Foundry-1C1C1C)
![CI](https://github.com/KrishOjha1810/nft-marketplace-foundry/actions/workflows/test.yml/badge.svg)

## Overview

`NFTMarketplace` lets any NFT owner list an ERC721 or ERC1155 token for sale and lets buyers purchase it using either native ETH or an ERC20 token. A fixed protocol fee of 0.55% is taken from every completed sale and accumulated in the contract, where the marketplace owner can later withdraw it.

The contract is non-custodial for listings: NFTs stay in the seller's wallet until a sale completes, and the marketplace moves them directly from seller to buyer using the approvals granted up front. To enforce this, the contract intentionally rejects any NFT sent to it via safe transfer.

Key pieces:

- `src/NFTMarketplace.sol`, core marketplace logic
- `test/NFT.t.sol`, Foundry tests with local mock tokens
- `script/deployNFT.s.sol`, Foundry deployment script

## Contract

### State

| Name | Type | Description |
| --- | --- | --- |
| `marketplaceFee` | `uint256` (public) | Accumulated, undistributed ETH fees collected from sales |
| `sales` | `mapping(uint256 => Sale)` (public) | All listings, keyed by an auto-incrementing sale id |

Each listing is stored as a `Sale`:

```solidity
struct Sale {
    address seller;
    address contractAddress;
    uint256 tokenId;
    uint256 quantity;
    uint256 price;
    address paymentToken; // address(0) means native ETH
    bool isERC1155;
    bool isActive;
}
```

### Functions

**`createSale(contractAddress, tokenId, quantity, price, paymentToken, isERC1155)`**

Creates a new listing from `msg.sender`. Validation differs by token standard:

- `price` must be greater than 0.
- ERC1155 (`isERC1155 == true`): `quantity` must be greater than 0, the seller must hold at least `quantity` of `tokenId`, and the seller must have called `setApprovalForAll(marketplace, true)`.
- ERC721 (`isERC1155 == false`): `quantity` must be exactly 1, the seller must be the current `ownerOf(tokenId)`, and the marketplace must be the approved address for that token (`getApproved(tokenId)`).

On success it assigns a new `saleId`, stores the `Sale`, and emits `SaleCreated`.

**`buy(saleID)` (payable)**

Purchases an active listing. The fee is computed as `price * 55 / 10000` (0.55%), and the seller receives `price - fee`:

- ETH listings (`paymentToken == address(0)`): the buyer must send `msg.value >= price`, and `sellerAmount` ETH is forwarded to the seller.
- ERC20 listings: `sellerAmount` is pulled from the buyer to the seller via `transferFrom` (the buyer must approve the marketplace first).

The NFT is then transferred from seller to buyer (`safeTransferFrom`, with `quantity` for ERC1155). The listing is marked inactive, `marketplaceFee` is increased by `fee`, and `SaleCompleted` is emitted.

**`withdrawFees()` (onlyOwner)**

Transfers the full accumulated `marketplaceFee` (ETH) to the contract owner and resets the balance to 0. Reverts when there is nothing to withdraw.

**`onERC721Received` / `onERC1155Received`**

Both hooks revert by design, so the marketplace contract can never become the custodian of an NFT through a safe transfer.

### Events

```solidity
event SaleCreated(
    uint256 saleId,
    address indexed seller,
    address indexed contractAddress,
    uint256 tokenId,
    uint256 quantity,
    uint256 price,
    address paymentToken,
    bool isERC1155
);

event SaleCompleted(
    uint256 saleId,
    address indexed buyer,
    uint256 price,
    address paymentToken
);
```

## Features

- ERC721 and ERC1155 listings from a single contract
- Payment in native ETH or any ERC20 token (chosen per listing)
- Fixed 0.55% protocol fee accrued on-chain and withdrawable by the owner
- Non-custodial listings: NFTs remain with the seller until sale settlement
- Owner access control via OpenZeppelin `Ownable`
- Receiver hooks that block accidental NFT custody

## Tech stack

- [Foundry](https://book.getfoundry.sh/) (forge) for building, testing, and deployment
- [forge-std](https://github.com/foundry-rs/forge-std) for the test harness and scripting utilities
- [OpenZeppelin Contracts](https://github.com/OpenZeppelin/openzeppelin-contracts) for `Ownable` and the ERC20 / ERC721 / ERC1155 interfaces and mock token implementations
- Solidity 0.8.x

## Getting started

### Prerequisites

Install Foundry if you do not already have it:

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### Install dependencies

Dependencies are tracked as git submodules. After cloning, pull them in with:

```bash
forge install
```

### Build

```bash
forge build
```

### Test

```bash
forge test
```

### Deploy

The deployment script in `script/deployNFT.s.sol` deploys a fresh `NFTMarketplace` and logs its address:

```bash
forge script script/deployNFT.s.sol:DeployNFT \
  --rpc-url <RPC_URL> \
  --private-key <PRIVATE_KEY> \
  --broadcast
```

Replace `<RPC_URL>` with your target network endpoint and `<PRIVATE_KEY>` with the deployer key. For real deployments prefer hardware signers or environment variables over inline keys.

## Testing

Tests live in `test/NFT.t.sol` and run against local mock tokens so no live network is needed:

- `MockERC721`, a minimal ERC721 with a public `mint(to, tokenId)`
- `MockERC1155`, a minimal ERC1155 with a public `mint(to, tokenId, amount)`
- `MockERC20`, an ERC20 minted with an initial supply plus a `mint(to, amount)` helper

The current suite covers `testCreateSaleERC721`, which mints an ERC721 to a seller, approves the marketplace, calls `createSale`, and asserts that every field of the stored `Sale` (seller, contract address, token id, quantity, price, payment token, `isERC1155`, and `isActive`) is written correctly.

## Continuous integration

The GitHub Actions workflow in `.github/workflows/test.yml` runs on every push and pull request (under the `ci` Foundry profile) and checks out submodules recursively, installs Foundry, then runs `forge fmt --check`, `forge build --sizes`, and `forge test -vvv`.

## Roadmap

- Order cancellation by the seller
- Expiry timestamps for listings
- Royalty support (ERC2981)
- Configurable marketplace fee
- Batch listings and batch buys
- Broader test coverage (reverts, edge cases, fee withdrawal, ERC1155 and ERC20 paths)

## Author

Krish Ojha
