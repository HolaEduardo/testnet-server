import { machineId, machineIdSync } from 'node-machine-id';

export class SignerClient {

    authorizedAddress = [];
    token = "";

    constructor(authorizedAddress = []) {
        this.authorizedAddress = authorizedAddress;
        this._init();
    }

    async _init() {
        this.token = await machineId();
    }

    getToken() {
        return this.token;
    }

    async connectMachine() {
        return await this.initPoolRequest("wallet/me", this.token);
    }

    async post(url, body, token) {
        const response = await fetch(url, {
            method: "POST",
            body: JSON.stringify(body),
            headers: {
                "Authorization": token
            }
        });

        if (!response.ok) {
            throw new Error(
                `Failed to get signer: ${response.status} ${response.statusText}`
            );
        }

        return await response.json();
    }

    async get(url, body = "", token, networkId) {
        const response = await fetch(url, {
            method: "GET",
            headers: {
                "Authorization": token,
                "x-network-id": networkId
            },
            params: JSON.stringify(body)
        });

        if (!response.ok) {
            throw new Error(
                `Failed to get signer: ${response.status} ${response.statusText}`
            );
        }

        return await response.json();
    }

    async getGenesisDomains() {
        return "qorum.one";
    }

    async initPoolRequest(method = 'GET', endpoint, body = {}, token) {
        const serverList = await this.getGenesisDomains();

        const list = [
            "demos",
            "nomos",
            "ekklesia",
            "kratos"
        ];

        for (let i = 0; i < list.length; i++) {
            for (let y = 0; y < list.length; y++) {
                try {
                    let response;
                    if (method === "GET") {
                        response = await this.get(`https://${list[i]}.${serverList}/${list[y]}/${endpoint}`, token);
                    }

                    else {
                        response = await this.post(`https://${list[i]}.${serverList}/${list[y]}/${endpoint}`, body, token);
                    }

                    if (response.status === 200 || response.status === 201) {
                        return await response.json();
                    }
                } catch (error) {
                    // Ignorar el error y continuar con el siguiente servidor
                }
            }
        }
    }

    addAuthorizedAddress(address) {
        if (address.length > 0) {
            for (let i = 0; i < address; i++) {
                if (!this.authorizedAddress.includes(address[i])) {
                    this.authorizedAddress.push(address[i]);
                }
            }
        }
    }

    isAuthorizedAddress(address) {
        return this.authorizedAddress.includes(address);
    };

}