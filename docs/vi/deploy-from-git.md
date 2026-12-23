# Deploy ứng dụng từ Git

[English](../deploy-from-git.md) · Tiếng Việt

Trang này dành cho developer có repo và muốn chạy nó trong một project, và cho quản trị viên nối KubeNice với Git server. KubeNice đọc repo, tìm hiểu repo đóng gói kiểu gì rồi deploy thành một **Git app**. Từ đó, branch đã chọn có commit mới, hoặc có tag mới, là nó deploy. Bản mới chạy không ổn thì nó quay về bản trước.

| Thao tác | Quyền |
|---|---|
| Kết nối GitHub, lưu credential dùng chung cho mọi project | `app-credentials:manage` |
| Xem Git app và lịch sử của nó | `apps:read` |
| Deploy ngay, hủy, quay lại bản cũ | `apps:operate` |
| Tạo, sửa, xóa Git app, tạo deploy hook | `apps:manage` |

Để bắt đầu, mở trang triển khai ứng dụng, chọn **Từ Git repo**, chọn repo rồi bấm **Deploy**. Trước khi deploy, trang này cho xem sẽ chạy những gì, còn thiếu giá trị nào và phần nào không mang sang được.

## Kết nối GitHub

Quản trị viên làm một lần, ở **Quản trị → Credentials dùng chung**. KubeNice tạo một GitHub App trên tài khoản cá nhân, organization hoặc GitHub Enterprise Server. Xác nhận trên GitHub, rồi chọn những repo sẽ cài App vào. Không phải copy token hay key nào. Phải làm xong trong một giờ, quá giờ thì làm lại từ đầu.

App xin các quyền:

- đọc code, metadata và các lần chạy workflow
- ghi commit status, để hiện kết quả deploy trên commit

Project nào cũng dùng được mọi kết nối, nên chỉ cài App vào những repo mà người có quyền deploy được phép đọc.

**Có địa chỉ công khai** thì GitHub báo cho KubeNice mỗi khi có push, và KubeNice kiểm tra repo ngay. Đặt `--external-url` hoặc `KUBENICE_EXTERNAL_URL` (xem [configuration.md](configuration.md)) thành địa chỉ bắt đầu bằng `https://` mà GitHub gọi tới được. Làm việc này trước khi kết nối. Đặt hoặc đổi địa chỉ sau đó thì xóa kết nối rồi kết nối lại GitHub.

**Không có địa chỉ công khai** thì mọi thứ khác vẫn vậy. KubeNice kiểm tra từng repo mỗi phút một lần, không cần ai từ internet gọi vào.

Kết nối đang có Git app dùng thì không xóa được.

## Dùng Git server khác

URL repo dạng HTTPS hay SSH nào cũng được. Với repo private, lưu một Git credential trước: access token, username kèm mật khẩu, hoặc SSH key. Credential thuộc về một project, hoặc dùng chung cho mọi project ở **Quản trị → Credentials dùng chung → Git credentials**.

Git server nằm trong cluster hoặc mạng nội bộ cũng dùng được, miễn là `https://` hoặc SSH. `http://` thường thì KubeNice từ chối. Chứng chỉ tự ký thì thêm chứng chỉ của CA vào credential.

Những repo này cũng được kiểm tra mỗi phút một lần. KubeNice không chờ CI của chúng và không ghi kết quả lên commit, hai việc đó cần kết nối GitHub.

### Deploy hook

Deploy hook là một URL bí mật, gọi vào thì KubeNice kiểm tra ngay repo và những image đang theo dõi. Tạo hook trong phần cài đặt của Git app rồi copy luôn, vì nó chỉ hiện một lần. Tạo cái mới thì cái cũ hết tác dụng. Git server hoặc CI phải gọi tới được KubeNice.

KubeNice bỏ qua nội dung request, nên hook không chọn được sẽ deploy cái gì. Với cùng một Git app, hai lần kiểm tra cách nhau ít nhất 10 giây.

Trên GitLab, lưu URL thành biến CI/CD dạng masked rồi gọi nó sau job push image:

```yaml
deploy:
  stage: deploy
  image:
    name: curlimages/curl
    entrypoint: [""]
  script:
    - curl --fail --request POST "$KUBENICE_DEPLOY_HOOK"
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
```

Thêm URL này làm webhook cho push event trong phần cài đặt của project cũng được.

Trên Gitea, mở cài đặt của repo, thêm webhook loại Gitea, dán URL vào ô target rồi chọn push event với method `POST`.

## KubeNice tìm những gì

KubeNice liệt kê mọi thứ nó deploy được, cái hợp nhất đứng đầu, và chọn cái khác được. Nó tìm sâu tối đa sáu cấp thư mục tính từ gốc, bỏ qua thư mục có tên bắt đầu bằng dấu chấm cùng `node_modules`, `vendor`, `testdata`, `dist`, `build` và `target`.

File có từ như `dev`, `test`, `local`, `override` hoặc `example` trong đường dẫn thì xếp sau các file Compose khác.

### Compose

KubeNice tìm `compose*.yaml`, `docker-compose*.yml` và các file YAML khác có `services`. Mỗi service thành một ứng dụng, giữ nguyên tên trong file, nên các service vẫn gọi nhau như trước. Service nào cũng phải có `image`.

```yaml
services:
  web:
    image: ghcr.io/acme/web:main
    ports:
      - "8080:8080"
    environment:
      DATABASE_URL: postgres://app:${DB_PASSWORD:?password of the database}@db:5432/app
    depends_on:
      migrate:
        condition: service_completed_successfully

  migrate:
    image: ghcr.io/acme/web:main
    command: ["./migrate"]
    restart: "no"
    environment:
      DATABASE_URL: postgres://app:${DB_PASSWORD:?password of the database}@db:5432/app
    depends_on:
      db:
        condition: service_healthy

  db:
    image: postgres:18
    environment:
      POSTGRES_USER: app
      POSTGRES_PASSWORD: ${DB_PASSWORD:?password of the database}
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "app"]
    volumes:
      - db-data:/var/lib/postgresql

volumes:
  db-data:
```

- Named volume thành persistent volume 10 GiB. Dung lượng và storage class đổi được.
- File như `./nginx.conf:/etc/nginx/nginx.conf` được mount với nội dung của commit đang deploy. Thư mục có tối đa 20 file và không có thư mục con cũng vậy. Mỗi service có tối đa 512 KiB file kiểu này.
- Thư mục tương đối không có trong repo, như `./data`, thành persistent volume.
- Service có `profiles` thì bị bỏ ra, trừ khi chọn profile của nó.

Hai Git app trong cùng project không thể cùng có service `db`. Đặt một trong hai sang project khác.

`depends_on` quyết định thứ tự deploy. Tab **Sơ đồ** của project cũng dựa vào đó để hiện service nào "cần" service nào.

### Swarm stack

File YAML có chữ `stack` trong tên được đọc như file Compose. File dưới `secrets:` nằm ở `/run/secrets/`, còn `configs:` nằm ở đường dẫn ghi trong file. Cái nào là `external` thì KubeNice hỏi nội dung.

Với `update_config.order`, `start-first` chạy bản mới lên rồi mới dừng bản cũ, `stop-first` thì ngược lại. Label Traefik có `Host(...)` được gợi ý làm tên miền. Sau này sửa label thì tên miền không đổi theo.

### Kustomize

KubeNice tìm thư mục có `kustomization.yaml`. Overlay không bị thư mục nào khác dùng thì xếp trước, trong số đó overlay có `prod` hoặc `production` trong đường dẫn đứng đầu. Mọi resource và base phải là file trong cùng repo. Đường dẫn từ xa bị từ chối, `helmCharts` cũng vậy.

### Kubernetes YAML

KubeNice tìm thư mục có file YAML chứa `apiVersion` và `kind`. Nó deploy các file nằm ngay trong thư mục đã chọn, không lấy thư mục con, tổng cộng tối đa 1 MiB.

Quy tắc của YAML dán tay cũng áp dụng ở đây, cho cả Kustomize và chart: object cấp cluster, RBAC, DaemonSet, Pod đứng riêng và CRD đều bị từ chối.

### Helm chart

KubeNice tìm `Chart.yaml`. Thêm được file values trong repo, file sau thắng file trước. Dependency phải commit sẵn trong `charts/`, vì KubeNice không tải chúng về.

## Giá trị và secret

File Compose cần gì mà repo không có thì KubeNice hỏi:

- `${NAME:?hint}` là bắt buộc, phần hint hiện cạnh ô nhập
- `${NAME}` thì có hỏi, để trống được
- `${NAME:-default}` thì không hỏi
- secret và config là `external` hoặc lấy từ môi trường thì bắt buộc

File `.env` nằm cạnh file Compose cũng được đọc, biến nào có trong đó thì không hỏi nữa. Đừng commit mật khẩu vào file này.

Giá trị được lưu ở dạng mã hóa. Biến được coi là secret khi tên có từ như `PASSWORD`, `PASS`, `SECRET`, `TOKEN` hoặc `KEY`, hoặc khi nó là địa chỉ của database, cache hay broker, như `DATABASE_URL`. Secret không bao giờ hiện lại, chỉ biết là đã đặt hay chưa, còn log deploy ghi `***` ở chỗ của nó. Secret ngắn hơn bốn ký tự thì không che được.

Sửa giá trị thì lần deploy sau mới có tác dụng. Commit mới cần một giá trị chưa đặt thì lần deploy đó lỗi, bản đang chạy giữ nguyên.

Các giá trị này chỉ dành cho file Compose và stack. Chart, Kustomize và YAML lấy giá trị từ repo, hoặc từ Secret trong project.

### Secret của project trong YAML, Kustomize và chart

Workload dùng được Secret khai báo trong chính repo đó. Nó cũng dùng được Secret đã tạo sẵn trong project, để mật khẩu không phải nằm trong Git, nhưng phải cho phép trước: thêm tên Secret vào danh sách Secret mà repo này được dùng, trong phần cài đặt của Git app. Không có bước này thì ai push được commit là đọc được mọi Secret trong project.

- Commit dùng Secret chưa được phép thì lần deploy đó lỗi trước khi thay đổi bất cứ thứ gì, bản đang chạy giữ nguyên. Quay lại bản cũ cũng theo quy tắc này.
- Tham chiếu tùy chọn (optional) cũng tính. `imagePullSecrets` thì không.
- Cho phép Secret chứa mật khẩu database thì cần quyền `databases:credentials`. Trỏ Git app sang repo khác thì lại cần quyền này.
- Cho phép trước khi Secret tồn tại cũng được. Lúc chạy mà thiếu thì Kubernetes báo.

## Image

### Registry private

Lưu một registry credential trong project, hoặc dùng chung cho mọi project ở **Quản trị → Credentials dùng chung → Container registry**. KubeNice chọn credential có server khớp với image. Credential của project được ưu tiên hơn credential dùng chung.

### Mỗi commit lấy image nào

Trong file Compose hoặc stack, một service theo dõi được image của nó. Mục này bật sẵn khi image nằm trên `ghcr.io` dưới đúng chủ của repo, hoặc khi label `org.opencontainers.image.source` của image ghi tên repo. Đổi được theo từng service. Với image `ghcr.io/acme/web:main`, KubeNice lấy cái đầu tiên có thật trong danh sách này:

1. `ghcr.io/acme/web:<commit>`, với commit ID đầy đủ
2. `ghcr.io/acme/web:sha-<7>`, với 7 ký tự đầu của commit ID
3. `ghcr.io/acme/web:main`, tag ghi trong file

Nó chạy đúng image đó, kể cả khi tag bị dời giữa lúc deploy. Cứ 2 phút KubeNice xem lại các image đang theo dõi, cái nào đổi thì deploy lại.

Image không theo dõi, như `postgres:18`, giữ nguyên bản đang chạy cho tới khi file ghi bản khác. Có commit mới cũng không làm nó khởi động lại.

### Push image cho từng commit bằng GitHub Actions

Workflow này push hai tag `<commit>` và `main` lên GHCR. Thay `acme/web` bằng tên của mình, GHCR chỉ nhận chữ thường.

```yaml
name: image
on:
  push:
    branches: [main]
permissions:
  contents: read
  packages: write
jobs:
  image:
    runs-on: ubuntu-latest
    env:
      IMAGE: ghcr.io/acme/web
    steps:
      - uses: actions/checkout@v7
      - name: Log in to GHCR
        run: echo "${{ secrets.GITHUB_TOKEN }}" | docker login ghcr.io -u "${{ github.actor }}" --password-stdin
      - name: Build and push
        run: |
          docker build \
            --label "org.opencontainers.image.source=https://github.com/${{ github.repository }}" \
            -t "$IMAGE:${{ github.sha }}" -t "$IMAGE:main" .
          docker push "$IMAGE:${{ github.sha }}"
          docker push "$IMAGE:main"
```

Package ở chế độ private thì lưu thêm registry credential cho `ghcr.io`.

## Migration và các service chạy một lần

Service chạy một lần thì mỗi lần deploy chạy đúng một lượt tới khi xong. KubeNice coi một service là chạy một lần khi:

- nó có `restart: "no"`, hoặc restart policy của stack là `none`
- nó có `on-failure` và có service khác chờ nó bằng `service_completed_successfully`
- nó có `on-failure`, không có port, không có health check, và tên có từ như `init`, `migrate`, `setup` hoặc `seed`

Service không ghi restart policy thì được giữ cho chạy mãi, nên nhớ đặt `restart: "no"` cho migration. Đổi theo từng service trong phần cài đặt của Git app cũng được.

Lần deploy nào có thay đổi thì mọi service chạy một lần đều chạy lại, kể cả khi bản thân nó không đổi. Viết migration sao cho chạy lần thứ hai không hỏng gì. Service nào chờ bằng `service_completed_successfully` thì migration xong xuôi mới được cập nhật. Migration lỗi trước khi có gì khác thay đổi thì lần deploy đó lỗi, bản đang chạy giữ nguyên.

Với `restart: "no"`, lỗi rồi là không chạy lại. Với `on-failure:3`, nó thử lại tối đa ba lần. Mỗi lượt phải xong trong thời gian chờ sẵn sàng, mặc định 10 phút.

Service chạy một lần của stack mà có `replicas: 0` thì bị bỏ ra, vì nó vốn để chạy tay.

## Chờ CI

Có kết nối GitHub thì lần deploy chờ mọi workflow của commit đó chạy xong.

- Có workflow lỗi hoặc bị hủy thì commit không được deploy, bản trước vẫn chạy.
- 2 phút mà chưa thấy workflow nào thì deploy luôn.
- 60 phút mà CI chưa xong thì lần deploy lỗi. Đặt được từ 5 đến 360 phút, hoặc tắt hẳn phần chờ.

Đang chờ mà có commit mới hơn thì commit đó thế chỗ. Lần deploy nào đã bắt đầu thay đổi service thì chạy cho xong.

Không có CI để chờ thì KubeNice có thể thấy commit trước khi image của nó ra đời. Khi đó tag trong file được dời là nó deploy image mới. Tag đó cũng chưa có thì nó thử lại cho tới khi hết thời gian chờ sẵn sàng.

## Khi bản mới chạy không ổn

Deploy thành công khi mọi service vừa đổi đều sẵn sàng và giữ được như vậy 30 giây. Deploy lỗi khi:

- có service chưa sẵn sàng sau 10 phút (đặt được từ 1 đến 120)
- có container đã khởi động lại 5 lần
- có pod sau 2 phút vẫn chưa chạy lên, ví dụ vì không kéo được image

Lúc đó KubeNice đưa mọi service về bản gần nhất còn chạy tốt, kèm lý do và đoạn cuối của log. Nó không tự thử lại commit đó. Push bản sửa, hoặc bấm **Deploy ngay**.

Lần deploy đầu tiên mà lỗi thì chưa có gì để quay về. Nó được giữ nguyên để xem lỗi ở đâu.

Thêm `healthcheck` cho các service. Không có health check thật thì KubeNice chỉ biết khi service crash, còn service vẫn chạy mà trả lời toàn lỗi thì nó không biết.

## Tự quay lại bản cũ

Mở **Lịch sử**, chọn một lần deploy đã thành công rồi bấm **Quay lại bản này**. Nó chạy với đúng cài đặt, giá trị và image của lần đó, không cần tới Git server hay CI. KubeNice giữ 50 lần deploy gần nhất, và lần thành công cuối cùng thì luôn được giữ.

Lần push tiếp theo lại deploy commit mới nhất. Không muốn vậy thì tắt tự động deploy trước.

**Quay lại không hoàn tác được mọi thứ**, dù mình bấm hay KubeNice tự làm:

- Thay đổi trong database vẫn còn, kể cả thay đổi do migration. Service chạy một lần không chạy lại.
- Dữ liệu trong volume giữ nguyên.
- Volume đã nới rộng thì không co lại.

Viết migration sao cho bản cũ vẫn chạy được với schema mới, và backup trước những migration rủi ro.

## Sửa ứng dụng do Git app quản lý

Trang của ứng dụng ghi tên Git app quản lý nó. Image, cài đặt và địa chỉ thì sửa trong repo hoặc trong phần cài đặt của Git app, không sửa trên ứng dụng, và cũng không xóa riêng nó được. Khởi động lại, scale, dừng và chạy vẫn làm được ở đó, các lần deploy sau giữ nguyên số bản đã đặt.

Sửa cài đặt thì lần deploy sau mới có tác dụng. Git app đã deploy thành công rồi thì không chuyển qua lại giữa file Compose, YAML và chart được, phải tạo Git app mới.

Commit nào bỏ một service đi thì KubeNice xóa ứng dụng đó và giữ lại volume của nó.

## Xóa Git app

**Xoá Git app** xóa các service và lịch sử của nó. Repo không bị đụng tới. Volume vẫn còn trong project, trừ khi chọn **Xoá luôn volume và dữ liệu trong đó**. Chọn mục này thì volume của những service mà các commit trước đã bỏ cũng bị xóa, và không lấy lại được.

## Những gì chưa hỗ trợ

- **Build image.** KubeNice không build từ Dockerfile. Service có `build:` mà không có `image:` thì không deploy được, phải build image trong CI.
- **Submodule và symbolic link.** KubeNice không đi theo chúng.
- **Repo lớn.** Mỗi commit tối đa 512 MiB và phải tải xong trong 2 phút. File đơn lẻ trên khoảng 100 MiB thì không đọc được, lần deploy đó lỗi và báo rõ.
- **Volume dùng chung.** Hai service mount cùng một volume thì mỗi bên được một volume riêng, không chung dữ liệu.
- **Một số cài đặt của Compose.** Trong đó có `privileged`, `cap_add`, `devices`, host networking, network alias, `read_only`, `tmpfs`, `ulimits`, đường dẫn tuyệt đối trên host và Docker socket. Service vẫn chạy mà không có chúng, còn trang deploy liệt kê những gì bị bỏ ở mục **Không mang sang được**.

## Khi có gì đó không chạy

- **`Instant deploys need a public address, and KubeNice has none set.`** Vẫn deploy được, chỉ chậm hơn tối đa một phút. Xem [Kết nối GitHub](#kết-nối-github).
- **`git repository does not exist or the credential cannot read it`** Kiểm tra URL và credential. Với GitHub thì xem App còn cài trên repo đó không. Ứng dụng vẫn chạy.
- **`git branch or tag not found`** Branch đã bị xóa hoặc đổi tên, hoặc chưa có tag nào khớp mẫu.
- **`a value is missing for SMTP_PASSWORD`** Đặt giá trị trong phần cài đặt của Git app rồi bấm **Deploy ngay**.
- **`the repository uses Secrets of the project that it may not use: ["smtp"]; allow them in the settings of the Git app`** Repo này được phép đọc Secret đó thì cho phép, rồi bấm **Deploy ngay**.
- **`These services need an image to be built first: web`** Thêm `image:` cho service và build nó trong CI.
- **`db already exists in the project and was not created by this Git app; use another project for one of them`** Chuyển một trong hai sang project khác, hoặc đổi tên service.
- **`CI run test ended as failure`** Mở link trong thông báo, sửa lỗi CI rồi push lại.
- **`CI did not finish within 60 minutes`** Xem CI có bị treo không, hoặc tăng giới hạn.
- **`Nothing this Git app uses has changed`** Đây không phải lỗi. Commit chỉ đổi những file mà ứng dụng không dùng, như README.
- **`web cannot start: ImagePullBackOff`** Image không tồn tại, hoặc project chưa có credential cho registry đó.
- **`web keeps crashing (exit code 1)`** Đọc đoạn cuối của log trong lần deploy.
- **`web was not ready within 10 minutes`** Kiểm tra health check và port, hoặc tăng thời gian chờ sẵn sàng.
- **`dependencies of the chart in "chart" are not in its charts/ directory`** Chạy `helm dependency build` rồi commit `charts/`.
- **`resource ... is not allowed in project namespaces`** Bỏ object đó khỏi repo, hoặc nhờ quản trị viên cài riêng.
