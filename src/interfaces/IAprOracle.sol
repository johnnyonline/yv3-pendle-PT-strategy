// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.23;

interface IAprOracle {

    /// @notice Register a strategy-specific APR oracle in the central AprOracle
    /// @param _strategy The strategy to set the oracle for
    /// @param _oracle The APR oracle contract
    function setOracle(
        address _strategy,
        address _oracle
    ) external;

}
