"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.ConfigServer = void 0;
var ConfigServer = /** @class */ (function () {
    function ConfigServer() {
        this.configQuorum = {
            demos: "http://localhost:4000",
            agora: "http://localhost:4001",
            namos: "http://localhost:4002",
            kritos: "http://localhost:4003",
        };
        this.configBank = {
            demos: "http://localhost:4004",
            agora: "http://localhost:4005",
            namos: "http://localhost:4006",
            kritos: "http://localhost:4007",
        };
    }
    ConfigServer.prototype.getConfigBank = function () {
        return this.configBank;
    };
    ConfigServer.prototype.getConfigQuorum = function () {
        return this.configQuorum;
    };
    return ConfigServer;
}());
exports.ConfigServer = ConfigServer;
