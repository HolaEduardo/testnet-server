import { Module } from '@nestjs/common';
import  ArtifactsService  from '@linealqorum/nestjs/dist/services/artifact/artifacts.service';
import { DeployController } from './controllers/deploy.controller';
import { WalletController } from "./controllers/walletController.controller";
import { InstitutionalController } from "./controllers/operationController.controller";
import { PaymasterController } from './controllers/paymaster.controller';
import { PaymasterService } from '@linealqorum/nestjs/dist/services/wallet/paymaster.service';
import { WalletService } from '@linealqorum/nestjs/dist/services/wallet/wallet.service';
import { DeployContractService } from '@linealqorum/nestjs/dist/services/deploy/deploy-contract.service';
import { OperationService } from '@linealqorum/nestjs/dist/services/signing/operation.service';
import { MessageSignerService } from '@linealqorum/nestjs/dist/services/signing/messageSigner.service';

@Module({
  imports: [],
  controllers: [
    DeployController,
    WalletController,
    InstitutionalController,
    PaymasterController
  ],
  providers: [
    WalletService,
    PaymasterService,
    ArtifactsService,
    DeployContractService,
    OperationService,
    MessageSignerService,
  ],
})
export class ApiHttpModule { }
