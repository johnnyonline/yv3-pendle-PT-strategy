// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.23;

/// @notice InfiniFi Gateway (USDC <-> iUSD) interface
interface IInfiniFiGateway {

    function mint(
        address _to,
        uint256 _amount
    ) external returns (uint256);

    function redeem(
        address _to,
        uint256 _amount,
        uint256 _minAssetsOut
    ) external returns (uint256);

    function getAddress(
        string memory _name
    ) external view returns (address);

}

/// @notice InfiniFi RedeemController interface
interface IRedeemController {

    function receiptToAsset(
        uint256 _receiptAmount
    ) external view returns (uint256);

}
