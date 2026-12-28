// SPDX-License-Identifier: MIT
pragma solidity 0.8.37;

import {Test} from "forge-std/Test.sol";
import {IERC1155} from "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";

contract WorkspaceTest is Test {
    function test_ERC1155InterfaceId() public pure {
        assertEq(bytes32(type(IERC1155).interfaceId), bytes32(bytes4(0xd9b67a26)));
    }
}
