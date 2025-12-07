// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.29;

import "forge-std/Test.sol";
import "../src/NFTMarketplace.sol";
import {ERC721} from "lib/openzeppelin-contracts/contracts/token/ERC721/ERC721.sol";
import {ERC1155} from "lib/openzeppelin-contracts/contracts/token/ERC1155/ERC1155.sol";
import {ERC20} from "lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";

contract MockERC721 is ERC721 {
    constructor() ERC721("MockERC721", "M721") {}

    function mint(address to, uint256 tokenId) external {
        _mint(to, tokenId);
    }
}

contract MockERC1155 is ERC1155 {
    constructor() ERC1155("") {}

    function mint(address to, uint256 tokenId, uint256 amount) external {
        _mint(to, tokenId, amount, "");
    }
}

contract MockERC20 is ERC20 {
    constructor() ERC20("MockERC20", "M20") {
        _mint(msg.sender, 10000 ether);
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract NFTMarketplaceTest is Test {
    NFTMarketplace marketplace;
    MockERC721 erc721;
    MockERC1155 erc1155;
    MockERC20 erc20;
    address seller = address(1);
    address buyer = address(2);

    function setUp() public {
        marketplace = new NFTMarketplace();
        erc721 = new MockERC721();
        erc1155 = new MockERC1155();
        erc20 = new MockERC20();

        vm.deal(seller, 10 ether);
        vm.deal(buyer, 10 ether);
    }

    function testCreateSaleERC721() public {
        vm.prank(seller);//making the seller msg.sender to create the sale 
        erc721.mint(seller,1);//mints token with id 1 and transfers it to seller

        // Approve marketplace to transfer the NFT
        erc721.approve(address(marketplace), 1);

        // Create sale
        marketplace.createSale(address(erc721), 1, 1, 1 ether, address(erc20), false);

        (
            address sellerAddress,
            address contractAddress, 
            uint256 tokenId, 
            uint256 quantity, 
            uint256 price, 
            address paymentToken, 
            bool isERC1155, 
            bool isActive
        ) = marketplace.sales(1);

        assertEq(sellerAddress, seller);//owner of NFT
        assertEq(contractAddress, address(erc721));
        assertEq(tokenId, 1);
        assertEq(quantity, 1);
        assertEq(price, 1 ether);
        assertEq(paymentToken, address(erc20));
        assertEq(isERC1155, false);
        assertTrue(isActive);
    }
}