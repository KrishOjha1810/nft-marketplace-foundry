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

    address seller = makeAddr("seller");
    address buyer = makeAddr("buyer");

    uint256 constant PRICE = 1 ether;
    // The contract takes a 0.55% fee: fee = price * 55 / 10000.
    uint256 constant FEE = (PRICE * 55) / 10000;
    uint256 constant SELLER_AMOUNT = PRICE - FEE;

    // The marketplace is owned by this test contract (it is the deployer), so it
    // must be able to receive the ETH that withdrawFees() sends to the owner.
    receive() external payable {}

    function setUp() public {
        marketplace = new NFTMarketplace();
        erc721 = new MockERC721();
        erc1155 = new MockERC1155();
        erc20 = new MockERC20();

        vm.deal(seller, 10 ether);
        vm.deal(buyer, 10 ether);
    }

    // ---- helpers --------------------------------------------------------

    function _listERC721ForEth(uint256 tokenId) internal {
        erc721.mint(seller, tokenId);
        vm.startPrank(seller);
        erc721.approve(address(marketplace), tokenId);
        marketplace.createSale(address(erc721), tokenId, 1, PRICE, address(0), false);
        vm.stopPrank();
    }

    // ---- createSale -----------------------------------------------------

    function testCreateSaleERC721() public {
        erc721.mint(seller, 1);
        vm.startPrank(seller);
        erc721.approve(address(marketplace), 1);
        marketplace.createSale(address(erc721), 1, 1, PRICE, address(erc20), false);
        vm.stopPrank();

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

        assertEq(sellerAddress, seller);
        assertEq(contractAddress, address(erc721));
        assertEq(tokenId, 1);
        assertEq(quantity, 1);
        assertEq(price, PRICE);
        assertEq(paymentToken, address(erc20));
        assertEq(isERC1155, false);
        assertTrue(isActive);
    }

    function testCreateSaleERC1155() public {
        erc1155.mint(seller, 7, 10);
        vm.startPrank(seller);
        erc1155.setApprovalForAll(address(marketplace), true);
        marketplace.createSale(address(erc1155), 7, 5, PRICE, address(0), true);
        vm.stopPrank();

        (,, uint256 tokenId, uint256 quantity,,, bool isERC1155, bool isActive) = marketplace.sales(1);
        assertEq(tokenId, 7);
        assertEq(quantity, 5);
        assertTrue(isERC1155);
        assertTrue(isActive);
    }

    function testCreateSaleRevertsOnZeroPrice() public {
        erc721.mint(seller, 1);
        vm.startPrank(seller);
        erc721.approve(address(marketplace), 1);
        vm.expectRevert(bytes("The price should be greater than 0"));
        marketplace.createSale(address(erc721), 1, 1, 0, address(0), false);
        vm.stopPrank();
    }

    function testCreateSaleRevertsWhenNotOwner() public {
        erc721.mint(seller, 1);
        // buyer does not own token 1
        vm.prank(buyer);
        vm.expectRevert(bytes("You're not the owner of this NFT"));
        marketplace.createSale(address(erc721), 1, 1, PRICE, address(0), false);
    }

    function testCreateSaleRevertsWhenNotApproved() public {
        erc721.mint(seller, 1);
        vm.prank(seller);
        vm.expectRevert(bytes("Marketplace not approved to transfer ERC721 NFTs"));
        marketplace.createSale(address(erc721), 1, 1, PRICE, address(0), false);
    }

    function testCreateSaleERC721RevertsWhenQuantityNotOne() public {
        erc721.mint(seller, 1);
        vm.startPrank(seller);
        erc721.approve(address(marketplace), 1);
        vm.expectRevert(bytes("Quantity must be 1 for an ERC721"));
        marketplace.createSale(address(erc721), 1, 2, PRICE, address(0), false);
        vm.stopPrank();
    }

    // ---- buy (ERC721) ---------------------------------------------------

    function testBuyERC721WithEth() public {
        _listERC721ForEth(1);

        uint256 sellerBefore = seller.balance;
        vm.prank(buyer);
        marketplace.buy{value: PRICE}(1);

        assertEq(erc721.ownerOf(1), buyer);
        assertEq(seller.balance, sellerBefore + SELLER_AMOUNT);
        assertEq(marketplace.marketplaceFee(), FEE);
        assertEq(address(marketplace).balance, FEE);

        (,,,,,,, bool isActive) = marketplace.sales(1);
        assertFalse(isActive);
    }

    function testBuyERC721WithErc20() public {
        erc721.mint(seller, 1);
        vm.startPrank(seller);
        erc721.approve(address(marketplace), 1);
        marketplace.createSale(address(erc721), 1, 1, PRICE, address(erc20), false);
        vm.stopPrank();

        erc20.mint(buyer, PRICE);
        vm.startPrank(buyer);
        erc20.approve(address(marketplace), PRICE);
        marketplace.buy(1);
        vm.stopPrank();

        assertEq(erc721.ownerOf(1), buyer);
        // NOTE: for ERC20 sales the contract only moves SELLER_AMOUNT from buyer to
        // seller; the fee is accounted in marketplaceFee but not actually collected
        // in the ERC20 (a known limitation documented in the README).
        assertEq(erc20.balanceOf(seller), SELLER_AMOUNT);
        assertEq(marketplace.marketplaceFee(), FEE);
    }

    function testBuyRevertsOnInsufficientEth() public {
        _listERC721ForEth(1);
        vm.prank(buyer);
        vm.expectRevert(bytes("Incorrect ETH amount"));
        marketplace.buy{value: PRICE - 1}(1);
    }

    function testBuyRevertsWhenSaleNotActive() public {
        _listERC721ForEth(1);
        vm.prank(buyer);
        marketplace.buy{value: PRICE}(1);

        // second buy of the same sale should fail
        vm.deal(buyer, 10 ether);
        vm.prank(buyer);
        vm.expectRevert(bytes("Sale is not active"));
        marketplace.buy{value: PRICE}(1);
    }

    // ---- buy (ERC1155) --------------------------------------------------

    function testBuyERC1155WithEth() public {
        erc1155.mint(seller, 3, 10);
        vm.startPrank(seller);
        erc1155.setApprovalForAll(address(marketplace), true);
        marketplace.createSale(address(erc1155), 3, 4, PRICE, address(0), true);
        vm.stopPrank();

        vm.prank(buyer);
        marketplace.buy{value: PRICE}(1);

        assertEq(erc1155.balanceOf(buyer, 3), 4);
        assertEq(erc1155.balanceOf(seller, 3), 6);
        assertEq(marketplace.marketplaceFee(), FEE);
    }

    // ---- withdrawFees ---------------------------------------------------

    function testWithdrawFees() public {
        _listERC721ForEth(1);
        vm.prank(buyer);
        marketplace.buy{value: PRICE}(1);

        uint256 ownerBefore = address(this).balance;
        marketplace.withdrawFees();

        assertEq(address(this).balance, ownerBefore + FEE);
        assertEq(marketplace.marketplaceFee(), 0);
    }

    function testWithdrawFeesRevertsWhenNoFees() public {
        vm.expectRevert(bytes("No fees to withdraw"));
        marketplace.withdrawFees();
    }

    function testWithdrawFeesRevertsForNonOwner() public {
        _listERC721ForEth(1);
        vm.prank(buyer);
        marketplace.buy{value: PRICE}(1);

        vm.prank(buyer);
        vm.expectRevert();
        marketplace.withdrawFees();
    }

    // ---- fee math -------------------------------------------------------

    function testFeeIsZeroPointFiveFivePercent() public pure {
        assertEq(FEE, 0.0055 ether);
        assertEq(SELLER_AMOUNT, PRICE - 0.0055 ether);
    }
}
