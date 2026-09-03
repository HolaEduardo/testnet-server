import { Module } from '@nestjs/common';
import { DeployController } from './controllers/deploy.controller';
import OperationSenderService from './services/signingServices/operationSender.service';
import ArtifactsService from './services/artifactServices/artifacts.service';
import {DeploymentService} from "./services/deployService/deployment.service";
import {SignerService} from "./services/signingServices/signer.service";
import DeployService from "./services/deployService/deploy.service";
import {CallsService} from "./services/artifactServices/callService";
import {WalletService} from './services/walletServices/wallet.service';
import {WalletController} from "./controllers/walletController.controller";
import {LinealIdentityService} from "./services/deployService/linealIdentity.service";
import {IdentityService} from "./services/userServices/linealIdentity.service";
import {UserController} from "./controllers/userController.controller";
import { MessageSignerService } from './services/signingServices/messageSigner.service';
import {InstitutionalController} from "./controllers/institutionalController.controller";
import { LinealInstitutionalService } from './services/institutionalServices/linealInstitutional.service';

@Module({
  imports: [],
  controllers: [
    DeployController,
      WalletController,
      UserController,
    InstitutionalController
  ],
  providers: [
    WalletService,
    LinealInstitutionalService,
    CallsService,
    ArtifactsService,
    SignerService,
    LinealIdentityService,
      IdentityService,
    DeployService,
    DeploymentService,
    OperationSenderService,
    MessageSignerService,
  ],
})
export class ApiHttpModule { }
