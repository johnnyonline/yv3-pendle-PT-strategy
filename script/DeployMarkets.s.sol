// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.23;

import {StrategyFactory} from "../src/StrategyFactory.sol";
import {InfinifiExchange} from "../src/periphery/InfinifiExchange.sol";
import {IMorphoChainlinkOracleV2Factory} from "../src/interfaces/IMorphoChainlinkOracleV2Factory.sol";
import {IPendleMarket, IPendleOracle} from "../src/interfaces/IPendle.sol";
import {IStrategyInterface} from "../src/interfaces/IStrategyInterface.sol";
import {ICommonReportTrigger} from "../src/interfaces/ICommonReportTrigger.sol";
import {IAprOracle} from "../src/interfaces/IAprOracle.sol";

import "forge-std/Script.sol";

// ---- Usage ----
// forge script script/DeployMarkets.s.sol:DeployMarkets --verify -g 150 --etherscan-api-key $KEY --rpc-url $RPC_URL --broadcast

// ---- After (SMS) ----
// MetaExchange (0x3E7A91F87c1b6C9D8FA806235fd69Aa0D7577caA):
//   setAllowedExchange(InfinifiExchange, true)
//   setRoute(USDC, iUSD, [InfinifiExchange]) + setRoute(iUSD, USDC, [InfinifiExchange])
//   setRoute(USDC, cUSD, [CapUSDExchange 0xf77fce7a8fF2B6a04EEa5fb8675fdC74E1c54950]) + setRoute(cUSD, USDC, [same])
// Strategies: acceptManagement()

contract DeployMarkets is Script {

    address private constant DEPLOYER = 0x420ACF637D662b80cca8bEfb327AA24039E7e0Fa; // johnnyonline.eth
    address private constant SMS = 0x16388463d60FFE0661Cf7F1f31a7D658aC790ff7; // sms mainnet
    address private constant YVUSD = 0x696d02Db93291651ED510704c9b286841d506987;

    address private constant FACTORY = 0x57ACE4ca25EE51901380b61a196870BbDDA9b816;

    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address private constant CUSD = 0xcCcc62962d17b8914c62D74FfB843d73B2a3cccC;
    address private constant IUSD = 0x48f9e38f3070AD8945DFEae3FA70987722E3D89c;

    // STCUSD-MAINNET-MAR2027
    address private constant STCUSD_LP = 0x0A215D6032a73c3fE9022365F10ff76a977B9Dd0;

    // SIUSD-MAINNET-JAN2027
    address private constant SIUSD_LP = 0xD44f2630260FF3805d7Cb317d4F6740b0044c408;

    // Morpho oracle deployment (base = collateral = cUSD, quote = loan = USDC)
    address private constant MORPHO_ORACLE_FACTORY = 0x3A7bB36Ee3f3eE32A60e9f2b33c1e5f2E83ad766;
    address private constant USDC_USD_FEED = 0x8fFfFfd4AfB6115b954Bd326cbe7B4BA576818f6;
    address private constant CUSD_USD_FEED = 0x9A5a3c3Ed0361505cC1D4e824B3854De5724434A; // RedStone cUSD_FUNDAMENTAL

    // Morpho's iUSD/USDC oracle
    address private constant IUSD_ORACLE = 0x570F093895fEA613e9eD7Ff10DD135E4026A7D34;

    // Pendle's "pyYtLpOracle" Oracle on mainnet
    IPendleOracle private constant PENDLE_ORACLE = IPendleOracle(0x5542be50420E88dd7D5B4a3D488FA6ED82F6DAc2);

    // Periphery registries
    address private constant PT_MAXI_APR_ORACLE = 0x7caD38C514eB1369AB5373F16D2fb469E1Fd544f;
    address private constant FIXED_REPORT_TRIGGER = 0xb9F57B62Cbe9463da16E5b75e3B809321a0eA871;
    ICommonReportTrigger private constant COMMON_REPORT_TRIGGER =
        ICommonReportTrigger(0xf8dF17a35c88AbB25e83C92f9D293B4368b9D52D);
    IAprOracle private constant CENTRAL_APR_ORACLE = IAprOracle(0x1981AD9F44F2EA9aDd2dC4AD7D075c102C70aF92);

    function run() external {
        uint256 _privateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address _deployer = vm.addr(_privateKey);
        require(_deployer == DEPLOYER, "!deployer");

        vm.startBroadcast(_privateKey);

        // Deploy the USDC <-> iUSD venue for the MetaExchange
        address _exchange = address(new InfinifiExchange());

        // Deploy the Morpho oracle pricing cUSD (collateral) in USDC (loan) terms
        address _cusdOracle = IMorphoChainlinkOracleV2Factory(MORPHO_ORACLE_FACTORY)
            .createMorphoChainlinkOracleV2(
                address(0), // baseVault
                1, // baseVaultConversionSample
                CUSD_USD_FEED, // baseFeed1
                address(0), // baseFeed2
                18, // baseTokenDecimals (cUSD)
                address(0), // quoteVault
                1, // quoteVaultConversionSample
                USDC_USD_FEED, // quoteFeed1
                address(0), // quoteFeed2
                6, // quoteTokenDecimals (USDC)
                bytes32(0) // salt
            );

        address _stcusdStrategy = _deployMarket(CUSD, STCUSD_LP, _cusdOracle, "stcUSD Pendle PT Maxi");
        address _siusdStrategy = _deployMarket(IUSD, SIUSD_LP, IUSD_ORACLE, "siUSD Pendle PT Maxi");

        vm.stopBroadcast();

        console.log("-----------------------------");
        console.log("InfinifiExchange deployed at: ", _exchange);
        console.log("cUSD/USDC Morpho oracle deployed at: ", _cusdOracle);
        console.log("stcUSD Strategy deployed at: ", _stcusdStrategy);
        console.log("siUSD Strategy deployed at: ", _siusdStrategy);
        console.log("-----------------------------");
    }

    function _deployMarket(
        address _pendleToken,
        address _lp,
        address _oracle,
        string memory _name
    ) internal returns (address _strategy) {
        // Bump the Pendle oracle cardinality if needed
        (bool _increaseCardinalityRequired,,) = PENDLE_ORACLE.getOracleState(_lp, 1800);
        if (_increaseCardinalityRequired) IPendleMarket(_lp).increaseObservationsCardinalityNext(165);

        // Deploy the strategy through the factory (keeper / fee recipient / emergency admin are wired there)
        _strategy = StrategyFactory(FACTORY)
            .newStrategy(
                USDC, // asset
                _pendleToken, // pendleToken
                _lp, // market
                _oracle, // oracle
                _name // name
            );

        // Accept management to finish configuring, then hand off to the SMS
        IStrategyInterface strategy = IStrategyInterface(_strategy);
        strategy.acceptManagement();
        strategy.setProfitMaxUnlockTime(0);
        strategy.setPerformanceFee(0);
        strategy.setMinTendInterval(6 hours);
        strategy.setMaxPendleTokenToSwap(25_000 * 1e18);
        strategy.setAllowed(YVUSD);

        COMMON_REPORT_TRIGGER.setCustomStrategyTrigger(_strategy, FIXED_REPORT_TRIGGER);
        CENTRAL_APR_ORACLE.setOracle(_strategy, PT_MAXI_APR_ORACLE);

        strategy.setPendingManagement(SMS);
    }

}

// InfinifiExchange deployed at:  0xb9dc0Cd5BeDF9192ff6eA1B64F5b0Ca0397d1Df6
// cUSD/USDC Morpho oracle deployed at:  0x3020994d9cAf8A29d81d41a4f38397d86bC0ADdb
// stcUSD Strategy deployed at:  0x31CeeE6D635083304bf52c451e9eE1b07bB04c0C
// siUSD Strategy deployed at:  0x621B4F1308edDd8f8805f17E963d6506b12246C5