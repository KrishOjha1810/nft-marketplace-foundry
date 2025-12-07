# NFT Marketplace (ERC721 + ERC1155) with Fee & Tests

A minimal NFT marketplace built with **Solidity** and **Foundry** that supports:

- ERC721 & ERC1155 NFTs
- ETH and ERC20 as payment tokens
- Marketplace fee accumulation & withdrawal
- Basic unit testing using Foundry

---

##   Overview

This contract lets NFT owners list their ERC721 or ERC1155 tokens for sale and allows buyers to purchase them using either:

- Native ETH, or
- Any ERC20 token

A small fee is taken on each sale and accumulated in the contract. The owner of the marketplace can later withdraw the collected fees.

Key pieces:

- `NFTMarketplace.sol` – core marketplace logic
- `NFTMarketplaceTest.t.sol` – Foundry tests with mock tokens
- `deployNFT.s.sol` – Foundry script to deploy the marketplace

---

## 🏗 Contract Design

### `NFTMarketplace`

**Struct:**

```solidity
struct Sale {
    address seller;
    address contractAddress;
    uint256 tokenId;
    uint256 quantity;
    uint256 price;
    address paymentToken;
    bool isERC1155;
    bool isActive;
}
```

<b> Core features: </b>
- Create Sale (createSale):
  - Supports both:
    - ERC721 (single token, quantity must be 1)
    - ERC1155 (multi-token, quantity > 0)

  - Validates:

    - Price > 0

    - Seller owns the NFT

    - Seller has given necessary approvals:

      - isApprovedForAll for ERC1155

      - getApproved(tokenId) for ERC721

    - For ERC1155, checks balanceOf(seller, tokenId) >= quantity

  - Stores sale details in a mapping by saleId

  - Emits SaleCreated

- Buy (buy):

  - Checks sale is active

  - Calculates fee:

    ```solidity
    uint256 fee = (sale.price * 55) / 10000;  // 0.55% - marketplace fee
    uint256 sellerAmount = sale.price - fee;
    ```
  - If paymentToken == address(0) → expects ETH:

    - msg.value must be at least sale.price

    - Transfers sellerAmount ETH to seller

  - Else (ERC20 payment):

    - Calls IERC20(paymentToken).transferFrom(buyer, seller, sellerAmount)

  - Transfers NFT from seller to buyer:

    - ERC1155 → safeTransferFrom(seller, buyer, tokenId, quantity, "")

    - ERC721 → safeTransferFrom(seller, buyer, tokenId)

  - Marks sale as inactive & increments marketplaceFee

  - Emits SaleCompleted

- Withdraw Fees (withdrawFees):

  - Only owner (from Ownable)

  - Withdraws accumulated marketplaceFee (in ETH) to the owner

  - Resets marketplaceFee to 0

- ERC721 / ERC1155 Receiver Hooks:

  - onERC721Received and onERC1155Received both revert

  - This makes sure the marketplace itself can’t accidentally receive NFTs via safe transfer

<b>🧪 Testing (Foundry) </b>

Tests are written using Foundry (forge-std/Test.sol) and local mock contracts.

Mocks
- MockERC721 – simple ERC721 with mint(address, tokenId)

- MockERC1155 – simple ERC1155 with mint(address, tokenId, amount)

- MockERC20 – basic ERC20 with initial supply and mint helper

NFTMarketplaceTest

Example test: testCreateSaleERC721:

- Sets up a seller and buyer with ETH using vm.deal

- Mints an ERC721 to seller

- Approves marketplace to transfer that NFT

- Calls createSale

- Asserts stored Sale fields:

- sellerAddress

- contractAddress

- tokenId

- quantity

- price

- paymentToken

- isERC1155

- isActive

🛠 Setup & Installation
Prerequisites
Foundry installed
(if not installed):

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

Install dependencies
If you cloned this repo fresh and libs are not 
present, run:

```bash
forge install
```

🔧 Build & Test
Build
```bash
forge build
```
Run tests
```bash
forge test
```
You should see the NFTMarketplaceTest test(s) run and pass.

🚀 Deploy
Deployment script: script/deployNFT.s.sol

Script:

```solidity
contract DeployNFT is Script {
    function run() external {
        vm.startBroadcast();
        NFTMarketplace marketplace = new NFTMarketplace();
        console.log("NFT Marketplace deployed at:", address(marketplace));
        vm.stopBroadcast();
    }
}
```
Example deployment command:

```bash
forge script script/deployNFT.s.sol:DeployNFT \
  --rpc-url <RPC_URL> \
  --private-key <PRIVATE_KEY> \
  --broadcast
```

Replace:

<RPC_URL> with your network RPC (e.g. Sepolia / Scroll / etc.)

<PRIVATE_KEY> with the deployer’s private key (or use --ledger / env vars in a real setup)

Future Improvements
- Add order cancellation by seller

- Add expiry timestamps for sales

- Add royalty support (ERC2981)

- Add configurable marketplace fee

- Add support for batch listings & batch buys

- Expand test coverage (reverts, edge cases, fee withdrawal, ERC1155 paths)

