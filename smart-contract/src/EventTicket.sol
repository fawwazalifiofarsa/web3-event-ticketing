// SPDX-License-Identifier: MIT
pragma solidity 0.8.37;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import {ERC1155Supply} from "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Supply.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";

/**
 * @title EventTicket
 * @notice Shared ERC-1155 contract for event tickets.
 * @dev Non-upgradeable. Deployment assigns the initial roles and creates no ticket supply.
 */
contract EventTicket is ERC1155Supply, AccessControl {
    /**
     * @notice A required constructor address is zero.
     */
    error ZeroAddress();

    /**
     * @notice Two or more initial roles were assigned to the same address.
     */
    error DuplicateSigner();

    /**
     * @notice The token address has no code or its decimals() call failed to return
     *         a single ABI word encoding six.
     */
    error InvalidSettlementToken();

    /**
     * @notice Role reserved for fiat payment operations.
     */
    bytes32 public constant PAYMENT_ROLE = keccak256("PAYMENT_ROLE");

    /**
     * @notice Role reserved for event verification.
     */
    bytes32 public constant VERIFIER_ROLE = keccak256("VERIFIER_ROLE");

    /**
     * @notice Settlement token address fixed at deployment.
     */
    address public immutable settlementToken;

    /**
     * @notice Configures the settlement token, metadata URI and initial role holders.
     * @dev All addresses must be nonzero. The three role holders must be distinct
     *      only at deployment. The administrator can later grant either role to itself.
     *      Checking token precision does not establish token authenticity.
     * @param admin Initial holder of DEFAULT_ADMIN_ROLE.
     * @param paymentSigner Initial holder of PAYMENT_ROLE.
     * @param verificationSigner Initial holder of VERIFIER_ROLE.
     * @param token Deployed settlement token that reports six decimals.
     * @param initialURI Shared ERC-1155 metadata URI template.
     */
    constructor(
        address admin,
        address paymentSigner,
        address verificationSigner,
        address token,
        string memory initialURI
    ) ERC1155(initialURI) {
        if (
            admin == address(0) ||
            paymentSigner == address(0) ||
            verificationSigner == address(0) ||
            token == address(0)
        ) revert ZeroAddress();

        // Separate the initial signers without restricting subsequent role grants.
        if (
            admin == paymentSigner ||
            admin == verificationSigner ||
            paymentSigner == verificationSigner
        ) revert DuplicateSigner();

        if (token.code.length == 0) revert InvalidSettlementToken();
        // Check the full ABI word so malformed metadata also gets the custom error.
        (bool success, bytes memory data) = token.staticcall(
            abi.encodeCall(IERC20Metadata.decimals, ())
        );
        if (!success || data.length != 32 || abi.decode(data, (uint256)) != 6)
            revert InvalidSettlementToken();

        settlementToken = token;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(PAYMENT_ROLE, paymentSigner);
        _grantRole(VERIFIER_ROLE, verificationSigner);
    }

    /**
     * @notice Checks whether the contract supports the requested interface.
     * @dev Delegates to both ERC1155 and AccessControl through the inheritance chain.
     * @param interfaceId ERC-165 interface identifier to check.
     * @return True if the interface is supported.
     */
    function supportsInterface(
        bytes4 interfaceId
    ) public view override(ERC1155, AccessControl) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
}
