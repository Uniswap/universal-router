// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import 'forge-std/Test.sol';
import {ActionConstants} from '@uniswap/v4-periphery/src/libraries/ActionConstants.sol';
import {UniversalRouter} from '../../contracts/UniversalRouter.sol';
import {IUniversalRouter} from '../../contracts/interfaces/IUniversalRouter.sol';
import {Dispatcher} from '../../contracts/base/Dispatcher.sol';
import {Commands} from '../../contracts/libraries/Commands.sol';
import {RouterParameters} from '../../contracts/types/RouterParameters.sol';
import {MockERC20} from './mock/MockERC20.sol';

/// @notice BALANCE_CHECK_ERC20 resolves its owner through the same sentinel table as every recipient field, so a
/// plan can check the caller's or the router's balance without encoding either address.
contract BalanceCheckERC20Test is Test {
    uint256 constant USER_BALANCE = 5 ether;
    uint256 constant ROUTER_BALANCE = 3 ether;

    UniversalRouter router;
    MockERC20 erc20;
    address user = makeAddr('user');

    function setUp() public {
        router = new UniversalRouter(
            RouterParameters({
                permit2: address(0),
                weth9: address(0),
                v2Factory: address(0),
                v3Factory: address(0),
                pairInitCodeHash: bytes32(0),
                poolInitCodeHash: bytes32(0),
                v4PoolManager: address(0),
                permissionsAdapterFactory: address(0),
                v3NFTPositionManager: address(0),
                v4PositionManager: address(0),
                spokePool: address(0)
            })
        );
        erc20 = new MockERC20();
        erc20.mint(user, USER_BALANCE);
        erc20.mint(address(router), ROUTER_BALANCE);
    }

    function _check(address owner, uint256 minBalance)
        internal
        view
        returns (bytes memory commands, bytes[] memory inputs)
    {
        commands = abi.encodePacked(bytes1(uint8(Commands.BALANCE_CHECK_ERC20)));
        inputs = new bytes[](1);
        inputs[0] = abi.encode(owner, address(erc20), minBalance);
    }

    function _expectBalanceTooLow() internal {
        vm.expectRevert(
            abi.encodeWithSelector(
                IUniversalRouter.ExecutionFailed.selector, 0, abi.encodePacked(Dispatcher.BalanceTooLow.selector)
            )
        );
    }

    function test_balanceCheck_msgSender_checksCaller() public {
        (bytes memory commands, bytes[] memory inputs) = _check(ActionConstants.MSG_SENDER, USER_BALANCE);
        vm.prank(user);
        router.execute(commands, inputs);

        // address(1) itself holds nothing, so the pass above can only come from the mapping
        (commands, inputs) = _check(ActionConstants.MSG_SENDER, USER_BALANCE + 1);
        _expectBalanceTooLow();
        vm.prank(user);
        router.execute(commands, inputs);
    }

    function test_balanceCheck_addressThis_checksRouter() public {
        (bytes memory commands, bytes[] memory inputs) = _check(ActionConstants.ADDRESS_THIS, ROUTER_BALANCE);
        vm.prank(user);
        router.execute(commands, inputs);

        (commands, inputs) = _check(ActionConstants.ADDRESS_THIS, ROUTER_BALANCE + 1);
        _expectBalanceTooLow();
        vm.prank(user);
        router.execute(commands, inputs);
    }

    function test_balanceCheck_literalOwner_unchanged() public {
        (bytes memory commands, bytes[] memory inputs) = _check(user, USER_BALANCE);
        router.execute(commands, inputs);

        (commands, inputs) = _check(user, USER_BALANCE + 1);
        _expectBalanceTooLow();
        router.execute(commands, inputs);
    }
}
