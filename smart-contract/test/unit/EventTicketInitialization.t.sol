// SPDX-License-Identifier: MIT
pragma solidity 0.8.37;

import {Test} from "forge-std/Test.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {IERC1155} from "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";
import {IERC1155MetadataURI} from "@openzeppelin/contracts/token/ERC1155/extensions/IERC1155MetadataURI.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";
import {EventTicket} from "../../src/EventTicket.sol";

import {MockUSDC} from "../mocks/MockUSDC.sol";

contract MockUSDCTest is Test {
    MockUSDC private token = new MockUSDC();

    function test_Metadata() public view {
        assertEq(token.name(), "Mock USDC");
        assertEq(token.symbol(), "mUSDC");
        assertEq(token.decimals(), 6);
    }

    function test_Mint() public {
        address recipient = makeAddr("recipient");
        token.mint(recipient, 12_500_000);
        assertEq(token.balanceOf(recipient), 12_500_000);
        assertEq(token.totalSupply(), 12_500_000);
    }
}

contract EventTicketInitializationTest is Test {
    string private constant URI = "ipfs://tickets/{id}.json";
    address private admin = makeAddr("admin");
    address private payment = makeAddr("payment");
    address private verifier = makeAddr("verifier");
    address private token;
    EventTicket private ticket;

    function setUp() public {
        token = address(new MockUSDC());
        ticket = new EventTicket(admin, payment, verifier, token, URI);
    }

    function test_InitialRolesAreIsolated() public view {
        bytes32 adminRole = ticket.DEFAULT_ADMIN_ROLE();
        bytes32 paymentRole = ticket.PAYMENT_ROLE();
        bytes32 verifierRole = ticket.VERIFIER_ROLE();

        assertTrue(ticket.hasRole(adminRole, admin));
        assertFalse(ticket.hasRole(paymentRole, admin));
        assertFalse(ticket.hasRole(verifierRole, admin));

        assertTrue(ticket.hasRole(paymentRole, payment));
        assertFalse(ticket.hasRole(adminRole, payment));
        assertFalse(ticket.hasRole(verifierRole, payment));

        assertTrue(ticket.hasRole(verifierRole, verifier));
        assertFalse(ticket.hasRole(adminRole, verifier));
        assertFalse(ticket.hasRole(paymentRole, verifier));

        assertFalse(ticket.hasRole(adminRole, address(this)));
        assertFalse(ticket.hasRole(paymentRole, address(this)));
        assertFalse(ticket.hasRole(verifierRole, address(this)));
    }

    function test_SettlementToken() public view {
        assertEq(ticket.settlementToken(), token);
    }

    function testFuzz_InitialMetadataURI(uint256 id) public view {
        assertEq(ticket.uri(id), URI);
    }

    function test_NoInitialSupply() public view {
        assertEq(ticket.totalSupply(), 0);
    }

    function test_Interfaces() public view {
        assertTrue(ticket.supportsInterface(type(IERC165).interfaceId));
        assertTrue(ticket.supportsInterface(type(IERC1155).interfaceId));
        assertTrue(ticket.supportsInterface(type(IERC1155MetadataURI).interfaceId));
        assertTrue(ticket.supportsInterface(type(IAccessControl).interfaceId));
        assertFalse(ticket.supportsInterface(0xffffffff));
    }

    function test_RevertWhen_ZeroAdmin() public {
        vm.expectRevert(EventTicket.ZeroAddress.selector);
        new EventTicket(address(0), payment, verifier, token, URI);
    }

    function test_RevertWhen_ZeroPayment() public {
        vm.expectRevert(EventTicket.ZeroAddress.selector);
        new EventTicket(admin, address(0), verifier, token, URI);
    }

    function test_RevertWhen_ZeroVerifier() public {
        vm.expectRevert(EventTicket.ZeroAddress.selector);
        new EventTicket(admin, payment, address(0), token, URI);
    }

    function test_RevertWhen_ZeroToken() public {
        vm.expectRevert(EventTicket.ZeroAddress.selector);
        new EventTicket(admin, payment, verifier, address(0), URI);
    }

    function test_RevertWhen_AdminIsPaymentSigner() public {
        vm.expectRevert(EventTicket.DuplicateSigner.selector);
        new EventTicket(admin, admin, verifier, token, URI);
    }

    function test_RevertWhen_AdminIsVerifier() public {
        vm.expectRevert(EventTicket.DuplicateSigner.selector);
        new EventTicket(admin, payment, admin, token, URI);
    }

    function test_RevertWhen_PaymentIsVerifier() public {
        vm.expectRevert(EventTicket.DuplicateSigner.selector);
        new EventTicket(admin, payment, payment, token, URI);
    }

    function test_RevertWhen_TokenHasNoCode() public {
        vm.expectRevert(EventTicket.InvalidSettlementToken.selector);
        new EventTicket(admin, payment, verifier, makeAddr("noCode"), URI);
    }

    function test_RevertWhen_TokenLacksDecimals() public {
        vm.expectRevert(EventTicket.InvalidSettlementToken.selector);
        new EventTicket(admin, payment, verifier, address(ticket), URI);
    }

    function testFuzz_RevertWhen_WrongDecimals(uint8 precision) public {
        vm.assume(precision != 6);
        vm.mockCall(token, abi.encodeCall(IERC20Metadata.decimals, ()), abi.encode(precision));
        vm.expectRevert(EventTicket.InvalidSettlementToken.selector);
        new EventTicket(admin, payment, verifier, token, URI);
    }

    function test_RevertWhen_MalformedDecimals() public {
        vm.mockCall(token, abi.encodeCall(IERC20Metadata.decimals, ()), hex"06");
        vm.expectRevert(EventTicket.InvalidSettlementToken.selector);
        new EventTicket(admin, payment, verifier, token, URI);
    }

    function test_AdminCanManageBothRolesAfterDeployment() public {
        bytes32 paymentRole = ticket.PAYMENT_ROLE();
        bytes32 verifierRole = ticket.VERIFIER_ROLE();
        vm.startPrank(admin);
        ticket.grantRole(paymentRole, admin);
        ticket.grantRole(verifierRole, admin);
        assertTrue(ticket.hasRole(paymentRole, admin));
        assertTrue(ticket.hasRole(verifierRole, admin));
        ticket.revokeRole(paymentRole, admin);
        ticket.revokeRole(verifierRole, admin);
        assertFalse(ticket.hasRole(paymentRole, admin));
        assertFalse(ticket.hasRole(verifierRole, admin));
        vm.stopPrank();
    }

    function test_NonAdminsCannotManageRoles() public {
        _checkUnauthorized(payment, ticket.VERIFIER_ROLE(), verifier);
        _checkUnauthorized(verifier, ticket.PAYMENT_ROLE(), payment);
        _checkUnauthorized(makeAddr("outsider"), ticket.PAYMENT_ROLE(), payment);
    }

    function _checkUnauthorized(address caller, bytes32 role, address holder) private {
        bytes memory reason = abi.encodeWithSelector(
            IAccessControl.AccessControlUnauthorizedAccount.selector,
            caller,
            ticket.DEFAULT_ADMIN_ROLE()
        );
        vm.startPrank(caller);
        vm.expectRevert(reason);
        ticket.grantRole(role, caller);
        vm.expectRevert(reason);
        ticket.revokeRole(role, holder);
        vm.stopPrank();
    }
}
