// SPDX-License-Identifier: AGPL-3.0
pragma solidity ^0.8.18;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

import {InfinifiExchange} from "../periphery/InfinifiExchange.sol";

contract InfinifiExchangeTest is Test {

    ERC20 public constant USDC = ERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    ERC20 public constant IUSD = ERC20(0x48f9e38f3070AD8945DFEae3FA70987722E3D89c);

    InfinifiExchange public exchange;

    address public user = address(10);

    function setUp() public {
        uint256 _blockNumber = 26_583_000; // Caching for faster tests
        vm.selectFork(vm.createFork(vm.envString("ETH_RPC_URL"), _blockNumber));

        exchange = new InfinifiExchange();
    }

    function test_roundTrip(
        uint256 _amount
    ) public {
        _amount = bound(_amount, 100 * 1e6, 100_000 * 1e6);

        deal(address(USDC), user, _amount);

        vm.startPrank(user);

        // USDC --> iUSD
        USDC.approve(address(exchange), _amount);
        uint256 _iusdOut = exchange.exchange(address(USDC), address(IUSD), _amount, _amount * 1e12);
        assertEq(_iusdOut, _amount * 1e12, "!iusdOut");
        assertEq(IUSD.balanceOf(user), _iusdOut, "!iusdBalance");
        assertEq(USDC.balanceOf(user), 0, "!usdcSpent");

        // iUSD --> USDC
        IUSD.approve(address(exchange), _iusdOut);
        uint256 _usdcOut = exchange.exchange(address(IUSD), address(USDC), _iusdOut, _amount);
        assertEq(_usdcOut, _amount, "!usdcOut");
        assertEq(USDC.balanceOf(user), _amount, "!usdcBalance");
        assertEq(IUSD.balanceOf(user), 0, "!iusdSpent");

        vm.stopPrank();

        // Nothing is left in the venue
        assertEq(USDC.balanceOf(address(exchange)), 0, "!usdcDust");
        assertEq(IUSD.balanceOf(address(exchange)), 0, "!iusdDust");
    }

    function test_zeroAmount() public {
        vm.prank(user);
        assertEq(exchange.exchange(address(USDC), address(IUSD), 0, 0), 0);
    }

    function test_minAmountOut_reverts() public {
        uint256 _amount = 1000 * 1e6;
        deal(address(USDC), user, _amount);

        vm.startPrank(user);
        USDC.approve(address(exchange), _amount);
        vm.expectRevert("!amountOut");
        exchange.exchange(address(USDC), address(IUSD), _amount, _amount * 1e12 + 1);
        vm.stopPrank();
    }

    function test_wrongPair_reverts() public {
        uint256 _amount = 1000 * 1e6;
        deal(address(USDC), user, _amount);

        vm.startPrank(user);
        USDC.approve(address(exchange), _amount);
        vm.expectRevert("!pair");
        exchange.exchange(address(USDC), address(USDC), _amount, 0);
        vm.stopPrank();
    }

}
