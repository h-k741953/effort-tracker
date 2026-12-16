package presenter

import (
	"net/http"

	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

var _ port.ProvisionContractOutputPort = (*ProvisionContractPresenter)(nil)

// ProvisionContractViewModel は E-10 の成功応答のボディ（空のオブジェクト `{}`）。
type ProvisionContractViewModel struct{}

// ProvisionContractPresenter は port.ProvisionContractOutputPort を実装する
// （リクエストごとに生成する。engineer-contract-provisioning.md AC-6-4-b）。
// エラーの対応表は errorResult の1つを共有し、新しい対応を足さない。
type ProvisionContractPresenter struct {
	result *Result
}

// NewProvisionContractPresenter は ProvisionContractPresenter を生成する。
func NewProvisionContractPresenter() *ProvisionContractPresenter {
	return &ProvisionContractPresenter{}
}

// Present は 200 と本文 `{}` を保持する。
func (p *ProvisionContractPresenter) Present() {
	p.result = &Result{StatusCode: http.StatusOK, Body: ProvisionContractViewModel{}}
}

// PresentError はエラーをステータス・code へ写して保持する。
func (p *ProvisionContractPresenter) PresentError(err error) {
	p.result = errorResult(err)
}

// Result は直近の結果を返す。一度も呼ばれていなければ ok は false。
func (p *ProvisionContractPresenter) Result() (Result, bool) {
	if p.result == nil {
		return Result{}, false
	}
	return *p.result, true
}
