# Estructura de Contratos

## 1. contracts
```
contracts/
├── core/
│   ├── LinealDeployer.sol
│   └── LinealQorum.sol
├── governance/
├── identity/
│   ├── LinealIdentity.sol
│   └── LinealIdentityFactory.sol
└── Counter.sol
```

## 2. pendantContract
```
pendantContract/
├── core/
│   ├── GenesisOne.sol
│   ├── GenesisVerifier.sol
│   ├── GenesisZero.sol
│   ├── Groth16Verifier.sol
│   ├── SecretVerifierGenesis.circom
│   └── secret.circom
├── economy/
│   ├── Liquidity/
│   │   ├── LinealLiquidityLocker.sol
│   │   └── LinealLiquidityLockerFactory.sol
│   ├── bank/
│   │   ├── credits/
│   │   │   └── LinealCredits.sol
│   │   ├── rewards/
│   │   │   └── LinealRewardsRouter.sol
│   │   ├── transactions/
│   │   │   ├── AdministrativeAuthorizationContract.sol
│   │   │   └── QorumTransaction.sol
│   │   ├── LinealEconomicKernel.sol
│   │   ├── LinealQorumBank.sol
│   │   ├── LinealQorumBankFactory.sol
│   │   └── LinealVesting.sol
│   ├── oracles/
│   │   ├── LinealMetrics.sol
│   │   └── LinealOracle.sol
│   ├── paymasters/
│   │   ├── LinealPayMaster.sol
│   │   └── LinealPayMasterFactory.sol
│   ├── timers/
│   │   └── LinealTimer.sol
│   └── tokens/
│       ├── CLPStablecoin.sol
│       ├── LinealStableCoin.sol
│       ├── Qorum.sol
│       ├── QorumCoin.sol
│       └── QorumFactory.sol
├── governance/
│   ├── institution/
│   │   ├── identity/
│   │   │   ├── LinealIdentity.sol
│   │   │   └── LinealIdentityFactory.sol
│   │   ├── LinealInstitution.sol
│   │   ├── LinealInstitutionFactory.sol
│   │   └── LinealRoles.sol
│   ├── LinealGuardians.sol
│   ├── LinealQorum.sol
│   └── LinealQorumGuardians.sol
├── interfaces/
│   ├── ICLPStablecoin.sol
│   ├── IDEXRouter.sol
│   ├── IFeeSplitter.sol
│   ├── IIncomeToken.sol
│   ├── ILinealIdentity.sol
│   ├── IMetricsAdapter.sol
│   └── IQorumsToken.sol
├── mocks/
│   ├── MockDEXRouter.sol
│   ├── MockERC20.sol
│   └── MockPaymentRouter.sol
├── tokens/
│   └── CLP_STABLECOIN_README.md
└── Counter.sol
```
