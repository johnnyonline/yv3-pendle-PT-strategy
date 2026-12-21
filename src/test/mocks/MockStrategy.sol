// SPDX-License-Identifier: AGPL-3.0
pragma solidity ^0.8.18;

import {PendlePTStrategy, ERC20} from "../../Strategy.sol";

interface IERC4626 {

    function convertToAssets(
        uint256 shares
    ) external view returns (uint256);
    function deposit(
        uint256 assets,
        address receiver
    ) external returns (uint256);
    function redeem(
        uint256 shares,
        address receiver,
        address owner
    ) external returns (uint256);

}

/// @notice Mock strategy that uses yBOLD as the asset and ysyBOLD as the pendle token
contract MockStrategy is PendlePTStrategy {

    constructor(
        address _asset,
        address _pendleToken,
        address _market,
        address _oracle,
        address _gov,
        string memory _name
    ) PendlePTStrategy(_asset, _pendleToken, _market, _oracle, _gov, _name) {}

    /// @notice Convert yBOLD to ysyBOLD
    function _convertAssetToPendleToken(
        uint256 _amount
    ) internal override {
        if (_amount == 0) return;
        asset.approve(address(PENDLE_TOKEN), _amount);
        IERC4626(address(PENDLE_TOKEN)).deposit(_amount, address(this));
    }

    /// @notice Convert ysyBOLD to yBOLD
    function _convertPendleTokenToAsset(
        uint256 _amount
    ) internal override {
        if (_amount == 0) return;
        IERC4626(address(PENDLE_TOKEN)).redeem(_amount, address(this), address(this));
    }

    /// @notice Price ysyBOLD in yBOLD
    function _pendleTokenInAsset(
        uint256 _pendleTokenAmount
    ) internal view override returns (uint256) {
        return IERC4626(address(PENDLE_TOKEN)).convertToAssets(_pendleTokenAmount);
    }

}
