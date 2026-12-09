// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.23;

interface ICommonReportTrigger {

    /// @notice Set a custom report trigger contract for a strategy
    /// @param _strategy The strategy to set the trigger for
    /// @param _trigger The custom trigger contract
    function setCustomStrategyTrigger(
        address _strategy,
        address _trigger
    ) external;

}
