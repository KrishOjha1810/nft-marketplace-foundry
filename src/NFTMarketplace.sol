// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import "lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "lib/openzeppelin-contracts/contracts/token/ERC721/IERC721.sol";
import "lib/openzeppelin-contracts/contracts/token/ERC1155/IERC1155.sol";
import "lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";

contract NFTMarketplace is Ownable {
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

    uint256 private saleId;
    uint256 public marketplaceFee;
    mapping(uint256 => Sale) public sales;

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

    constructor() Ownable(msg.sender) {}

    function createSale(
        address contractAddress,
        uint256 tokenId,
        uint256 quantity,
        uint256 price,
        address paymentToken,
        bool isERC1155
    ) external {
        address seller = msg.sender;

        if (price <= 0) revert('The price should be greater than 0');

        if (isERC1155) {
            if (quantity <= 0) revert('Quantity must be greater than 0');

            if (
                IERC1155(contractAddress).balanceOf(seller, tokenId) < quantity
            ) revert('Insufficient balance');

            if (
                !IERC1155(contractAddress).isApprovedForAll(seller, address(this)) //checks whether the seller has approved marketplace contract to manage all ERC1155 tokens
            ) revert("Marketplace not approved to transfer ERC1155 NFTs");
        } else {
            if (IERC721(contractAddress).ownerOf(tokenId) != seller)
                revert("You're not the owner of this NFT");

            if (quantity != 1) revert('Quantity must be 1 for an ERC721');

            if (
                IERC721(contractAddress).getApproved(tokenId) != address(this) //the the address that is approved is same as this marketplace address
            ) revert("Marketplace not approved to transfer ERC721 NFTs");
        }

        saleId += 1;
        sales[saleId] = Sale({
            seller: seller,
            contractAddress: contractAddress,
            tokenId: tokenId,
            quantity: quantity,
            price: price,
            paymentToken: paymentToken,
            isERC1155: isERC1155,
            isActive: true
        });

        emit SaleCreated(
            saleId,
            seller,
            contractAddress,
            tokenId,
            quantity,
            price,
            paymentToken,
            isERC1155
        );
    }
    //we need to call approve on ERC20 token to our contract before before buy();
    function buy(uint256 saleID) external payable {
        Sale memory sale = sales[saleID]; // Use memeory to modify isActive
        if (!sale.isActive) revert('Sale is not active');

        address buyer = msg.sender;
        uint256 fee = (sale.price * 55) / 10000;
        uint256 sellerAmount = sale.price - fee;

        if (sale.paymentToken == address(0)) {
            if (msg.value < sale.price) revert('Incorrect ETH amount');
            payable(sale.seller).transfer(sellerAmount);//to the owner of nft his eth amount 
        } else {
            IERC20(sale.paymentToken).transferFrom( //if not transfer the tokens 
                buyer,
                sale.seller,
                sellerAmount
            );
        }

        if (sale.isERC1155) {
            IERC1155(sale.contractAddress).safeTransferFrom(
                sale.seller,
                buyer,
                sale.tokenId,
                sale.quantity,
                ''
            );
        } else {
            IERC721(sale.contractAddress).safeTransferFrom(
                sale.seller,
                buyer,
                sale.tokenId
            );
        }

        sale.isActive = false;
        marketplaceFee += fee;

        emit SaleCompleted(saleID, buyer, sale.price, sale.paymentToken);
    }

    function withdrawFees() external onlyOwner {
        uint256 amount = marketplaceFee;
        if (amount <= 0) revert('No fees to withdraw');

        marketplaceFee = 0;
        payable(owner()).transfer(amount); //transferring owner the marketplacefee 
    }

    function onERC721Received(
        address,
        address,
        uint256,
        bytes memory
    ) external pure returns (bytes32) {
        revert("Your contract can't handle NFTs");
    }

    function onERC1155Received(
        address,
        address,
        uint256,
        uint256,
        bytes memory
    ) external pure returns (bytes32) {
        revert("Your contract can't handle NFTs");
    }
}
