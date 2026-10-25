import { Module } from '@nestjs/common';
import { DeployController } from './controllers/deploy.controller';
import { OperationService } from './services/signingServices/operation.service';
import ArtifactsService from './services/artifactServices/artifacts.service';
import {DeploymentService} from "./services/deployService/deployment.service";
import {SignerService} from "./services/signingServices/signer.service";
import {CallsService} from "./services/artifactServices/callService";
import {WalletService} from './services/walletServices/wallet.service';
import {WalletController} from "./controllers/walletController.controller";
import {IdentityService} from "./services/userServices/linealIdentity.service";
import { MessageSignerService } from './services/signingServices/messageSigner.service';
import {InstitutionalController} from "./controllers/operationController.controller";
import { LinealInstitutionalService } from './services/institutionalServices/linealInstitutional.service';
import { DeployContractService } from './services/deployService/deploy-contract.service';
import { PaymasterController } from './controllers/paymaster.controller';
import { PaymasterService } from './services/walletServices/paymaster.service';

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
    LinealInstitutionalService,
    CallsService,
    PaymasterService,
    ArtifactsService,
    SignerService,
      IdentityService,
    DeploymentService,
    DeployContractService,
    OperationService,
    MessageSignerService,
  ],
})
export class ApiHttpModule { }
