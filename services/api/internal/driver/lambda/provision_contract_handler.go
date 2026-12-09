package lambda

import (
	"context"
	"net/http"

	"github.com/h-k741953/effort-tracker/services/api/internal/adapter/controller"
	"github.com/h-k741953/effort-tracker/services/api/internal/adapter/gateway"
	"github.com/h-k741953/effort-tracker/services/api/internal/adapter/presenter"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/interactor"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// 本ファイルは ProvisionContract（E-10）の結線を置く
// （docs/specs/engineer-contract-provisioning.md AC-6-5）。

// ProvisionContractInvoker は ProvisionContract（E-10）の呼び出し先が満たす最小の interface。
type ProvisionContractInvoker interface {
	Execute(ctx context.Context, input port.ProvisionContractInput)
}

// BuildProvisionContractInvoker は gateway.DB と port.Clock から ProvisionContract の
// interactor を組み立てる関数を返す（6-5-c）。
func BuildProvisionContractInvoker(db gateway.DB, clock port.Clock) func(port.ProvisionContractOutputPort) ProvisionContractInvoker {
	provisioner := gateway.NewContractProvisioner(db)

	return func(output port.ProvisionContractOutputPort) ProvisionContractInvoker {
		return interactor.NewProvisionContract(provisioner, clock, output)
	}
}

// NewProvisionContractHandler は ProvisionContract（E-10）の http.Handler を返す。
// リクエストごとに presenter を生成する（6-5-c）。
func NewProvisionContractHandler(buildInvoker func(port.ProvisionContractOutputPort) ProvisionContractInvoker) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		output := presenter.NewProvisionContractPresenter()
		invoker := buildInvoker(output)

		controller.HandleProvisionContract(r, invoker, output)

		writeResultOrDelegate(w, output)
	})
}
