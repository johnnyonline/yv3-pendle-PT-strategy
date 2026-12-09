// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.23;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IInfiniFiGateway, IRedeemController} from "../interfaces/IInfiniFiGateway.sol";

contract InfinifiExchange {

    using SafeERC20 for ERC20;

    ERC20 public constant USDC = ERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    ERC20 public constant IUSD = ERC20(0x48f9e38f3070AD8945DFEae3FA70987722E3D89c);

    /// @notice InfiniFi Gateway (USDC <-> iUSD)
    IInfiniFiGateway public constant GATEWAY = IInfiniFiGateway(0x3f04b65Ddbd87f9CE0A2e7Eb24d80e7fb87625b5);

    constructor() {
        // Approve the Gateway to pull each direction
        USDC.forceApprove(address(GATEWAY), type(uint256).max); // mint pulls USDC
        IUSD.forceApprove(address(GATEWAY), type(uint256).max); // redeem pulls iUSD
    }

    function name() external pure returns (string memory) {
        return "InfinifiExchange";
    }

    /// @notice Convert `_amountIn` of `_from` into `_to` (USDC <-> iUSD only)
    /// @param _from The token to swap from (USDC or iUSD)
    /// @param _to The token to swap to (iUSD or USDC)
    /// @param _amountIn The amount of `_from` to swap
    /// @param _amountOutMin The minimum acceptable amount of `_to` out
    /// @return _amountOut The amount of `_to` sent back to the caller
    function exchange(
        address _from,
        address _to,
        uint256 _amountIn,
        uint256 _amountOutMin
    ) external returns (uint256 _amountOut) {
        if (_amountIn == 0) return 0;

        // Pull `_from` from the caller (the MetaExchange approved us)
        ERC20(_from).safeTransferFrom(msg.sender, address(this), _amountIn);

        if (_from == address(USDC) && _to == address(IUSD)) {
            // USDC --> iUSD, minted straight to the caller
            _amountOut = GATEWAY.mint(msg.sender, _amountIn);
        } else if (_from == address(IUSD) && _to == address(USDC)) {
            // iUSD --> USDC straight to the caller, all of it instantly or revert so nothing is ever queued
            IRedeemController _redeemController = IRedeemController(GATEWAY.getAddress("redeemController"));
            _amountOut = GATEWAY.redeem(msg.sender, _amountIn, _redeemController.receiptToAsset(_amountIn));
        } else {
            revert("!pair");
        }

        require(_amountOut >= _amountOutMin, "!amountOut");
    }

}
