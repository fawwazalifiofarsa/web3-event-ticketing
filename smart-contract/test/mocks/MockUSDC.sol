// SPDX-License-Identifier: MIT
pragma solidity 0.8.37;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title MockUSDC
 * @notice Test-only ERC-20 token with the same precision as USDC.
 * @dev Anyone can mint tokens. Unsuitable for production settlement.
 */
contract MockUSDC is ERC20 {
    /**
     * @notice Creates Mock USDC (mUSDC) with zero initial supply.
     */
    constructor() ERC20("Mock USDC", "mUSDC") {}

    /**
     * @notice Returns the decimal precision used for mock balances.
     * @return Six, making one token equal to 1,000,000 base units.
     */
    function decimals() public pure override returns (uint8) {
        return 6;
    }

    /**
     * @notice Mints mock tokens for test setup without caller restrictions.
     * @param recipient Nonzero address receiving the tokens.
     * @param amount Quantity in base units.
     */
    function mint(address recipient, uint256 amount) public {
        _mint(recipient, amount);
    }
}
