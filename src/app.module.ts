import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';

import { ApiHttpModule } from './api-http.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true, envFilePath: ['.env'] }),
    ApiHttpModule,
  ],
  controllers: [],
  providers: [],
})
export class AppModule {}
