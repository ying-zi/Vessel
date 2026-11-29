import SwiftUI

/// Compose 项目列表页：**只读**展示项目与状态，点卡片进详情页查看组成。
/// 刻意不在编排页提供任何启停/重启操作——`docker compose down` 会连容器一起删除
/// （用户实测「停止」后容器彻底消失），容器的启停统一在「容器」分区的卡片/详情页完成。
/// 列表行遵循统一卡片形态：左侧状态色条 + 状态徽章 + 信息；整行可点进详情。
struct ComposeListView: View {
    private let service = DockerService.shared

    @State private var projects: [DockerComposeProject] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchText = ""
    /// 点卡片进详情。Identifiable + Hashable 满足 navigationDestination(item:)。
    @State private var detailTarget: DockerComposeProject?

    /// 与容器/镜像/网络/卷分区统一：按项目名过滤搜索。
    private var filtered: [DockerComposeProject] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return projects }
        return projects.filter { $0.name.lowercased().contains(query) }
    }

    var body: some View {
        ZStack {
            List {
                if let error = errorMessage {
                    Section { Text(error).foregroundStyle(.red).font(.footnote) }
                }

                ForEach(filtered) { project in
                    composeRow(project)
                }

                if filtered.isEmpty && !isLoading && errorMessage == nil {
                    emptyView
                }
            }
            .listStyle(.insetGrouped)

            if isLoading && projects.isEmpty {
                ProgressView(L10n.t("Loading Compose projects…"))
            }
        }
        .searchable(text: $searchText, prompt: Text(L10n.t("Search Compose projects")))
        // 与容器/镜像/网络/卷分区统一：未聚焦时收缩为放大镜按钮，右上角工具栏结构一致。
        .searchToolbarBehavior(.minimize)
        .refreshable { await load() }
        .task { await load() }
        // 切服事件：清空旧服务器 Compose 项目并重载。
        .onReceive(AppEventBus.shared.serverChanges()) { _ in
            Task {
                projects = []
                await load()
            }
        }
        // 编排部署/容器变更事件：重载项目列表（模板部署成功会广播 containersChanged）。
        .onReceive(AppEventBus.shared.containerChanges()) { _ in
            Task { await load() }
        }
        // 点卡片进详情页（只读查看项目组成：概览 + 服务列表 + yml 内容）。
        .navigationDestination(item: $detailTarget) { project in
            ComposeProjectDetailView(project: project)
        }
    }

    // MARK: - 行

    /// 项目卡片：左侧色条 + 名称/状态徽章 + 配置路径 + 可点进详情的箭头。
    /// 刻意不放任何操作按钮：编排页只查看，启停统一在容器分区做。
    private func composeRow(_ project: DockerComposeProject) -> some View {
        ZStack(alignment: .leading) {
            Color(.secondarySystemGroupedBackground)
            HStack(spacing: 0) {
                StatusStripe(state: project.state)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    .padding(.vertical, 11)

                HStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up")
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(project.name)
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if !project.configFiles.isEmpty {
                            Text(project.configFiles)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer(minLength: 4)
                    StatusBadge(state: project.state)
                        .fixedSize()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.leading, 12)
                .padding(.trailing, 12)
                .padding(.vertical, 11)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
        .contentShape(Rectangle())
        .onTapGesture { detailTarget = project }
        .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var emptyView: some View {
        VStack(spacing: 10) {
            Image(systemName: "square.stack.3d.up")
                .font(.largeTitle)
                .foregroundStyle(.tertiary)
            Text(searchText.isEmpty
                 ? L10n.t("No Compose projects")
                 : L10n.t("No matching Compose projects"))
                .foregroundStyle(.secondary)
            Text(L10n.t("All Compose projects on this server appear here, including running, stopped and created ones."))
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - 加载

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            projects = try await service.fetchComposeProjects()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - 编排项目详情

/// 编排项目详情页：项目概览 + 服务/容器列表（可跳容器详情）+ yml 内容，并支持就地编辑 yml。
/// - 启停/重启/删除一律不提供：`docker compose down` 会连容器一起删除（用户实测容器消失），
///   容器的启停统一在「容器」分区卡片/详情页做。
/// - 编辑 yml 是唯一编排操作：sheet 承载编辑器（模态覆盖，不加深导航层级），
///   保存走「覆盖原文件 + `up -d`」——compose 按新 yml 重建受影响的容器，不会像 down 那样整体删除。
///   这正是「编排的真相来源是 yml」：改配置就改 yml，不去原地重建单个容器。
/// - 单服务的图形化编辑统一放在「容器详情页」（按 service 改 yml 再 up）；本页只管整份 yml。
struct ComposeProjectDetailView: View {
    let project: DockerComposeProject

    private let service = DockerService.shared
    @Environment(\.dismiss) private var dismiss

    @State private var services: [ComposeService] = []
    @State private var yaml: String = ""
    @State private var isLoading = true
    @State private var loadError: String?
    /// 就地编辑 yml：sheet 模态覆盖，不往导航栈再压一层。
    @State private var showEditor = false
    /// 保存为模板：命名弹窗。保存时把 ${VAR} 展开成当前实值，存成可一键还原的快照。
    @State private var showSaveTemplate = false
    @State private var templateName = ""
    @State private var templateSaved = false
    @State private var saveNote = ""  // 保存结果说明：快照成功 / 展开失败降级
    private let templateStore = ComposeTemplateStore.shared

    var body: some View {
        List {
            // 项目摘要：状态 + 配置文件路径。
            Section {
                HStack {
                    Text(L10n.t("Status"))
                    Spacer()
                    StatusBadge(state: project.state)
                }
                HStack(alignment: .top) {
                    Text(L10n.t("Config file"))
                    Spacer(minLength: 12)
                    Text(project.primaryConfigFile.isEmpty ? L10n.t("Unknown") : project.primaryConfigFile)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(3)
                }
                if !project.status.isEmpty {
                    InfoRow(title: L10n.t("Compose status"), value: project.status)
                }
            } header: {
                Text(L10n.t("Project overview"))
            }

            // 服务列表：点条目跨模块跳容器详情调用态。
            Section {
                if isLoading {
                    HStack {
                        ProgressView()
                        Text(L10n.t("Loading services…")).foregroundStyle(.secondary)
                    }
                } else if let error = loadError {
                    Text(error).foregroundStyle(.red).font(.footnote)
                } else if services.isEmpty {
                    Text(L10n.t("No services found for this project"))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(services) { svc in
                        Button {
                            openContainer(svc)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "cube.fill")
                                    .foregroundStyle(DockerStateStyle.color(svc.state))
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(svc.serviceName.isEmpty ? svc.containerName : svc.serviceName)
                                            .font(.subheadline.weight(.medium))
                                        StatusBadge(state: svc.state)
                                    }
                                    Text(svc.containerName)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                    if !svc.image.isEmpty {
                                        Text(svc.image)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(.tertiary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    if !svc.ports.isEmpty {
                                        Text(svc.ports)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } header: {
                Text(L10n.t("Services"))
            } footer: {
                Text(L10n.t("Tap a service to open its container details."))
            }

            // Compose 文件内容：展示 + 就地编辑入口。改配置就改这里的 yml，
            // 不再去容器详情页做「原地重建」——编排的真相来源是 yml。
            Section {
                if !yaml.isEmpty {
                    Text(yaml)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .lineSpacing(2)
                } else if !isLoading {
                    Text(loadError ?? L10n.t("Unknown"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button {
                    showEditor = true
                } label: {
                    Label(L10n.t("Edit compose file"), systemImage: "square.and.pencil")
                }
                .disabled(project.primaryConfigFile.isEmpty)
                Button {
                    templateName = project.name
                    showSaveTemplate = true
                } label: {
                    Label(L10n.t("Save as template"), systemImage: "doc.badge.plus")
                }
                .disabled(yaml.isEmpty)
            } header: {
                Text(L10n.t("Compose file content"))
            } footer: {
                Text(L10n.t("Edit and redeploy updates containers per the new yaml; it will not remove the project."))
            }
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        // 就地编辑：复用通用编辑器，existingConfigPath 模式覆盖原文件并 up -d（不删容器）。
        // 部署成功后重新载入本页，展示最新 yml 与服务状态；不广播 composeDeployed，避免弹走本页。
        .sheet(isPresented: $showEditor) {
            // 用 NavigationStack 包裹：编辑浮层需要标题栏承载右上角关闭箭头。
            // ComposeEditorView 在 push 场景由外层提供 NavigationStack，此处 sheet 需自带。
            NavigationStack {
                ComposeEditorView(
                    title: L10n.t("Edit compose file"),
                    projectName: project.name,
                    yaml: yaml,
                    existingConfigPath: project.primaryConfigFile,
                    onDeployed: {
                        showEditor = false   // 关掉编辑 sheet，回到详情页
                        await load()          // 展示最新 yml 与服务状态
                    }
                )
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        DismissChevronButton()
                    }
                }
            }
        }
        // 保存为模板：弹窗命名。先把 ${VAR} 展开成当前实值存成快照，
        // 这样从模板部署时 yml 已是完整配置，一键即可还原当前容器。
        .alert(L10n.t("Save as template"), isPresented: $showSaveTemplate) {
            TextField(L10n.t("Template name"), text: $templateName)
            Button(L10n.t("Cancel"), role: .cancel) {}
            Button(L10n.t("Save")) {
                Task { await saveTemplate() }
            }
        } message: {
            Text(L10n.t("Variables will be resolved to current values and saved as a snapshot. Deploying from it recreates this setup."))
        }
        .alert(L10n.t("Saved"), isPresented: $templateSaved) {
            Button(L10n.t("OK"), role: .cancel) {}
        } message: {
            Text(saveNote)
        }
        // 切服 / 容器变更：本页数据属于旧服务器或已过期，pop 回列表让列表自己刷新。
        .onReceive(AppEventBus.shared.serverChanges()) { _ in dismiss() }
        .onReceive(AppEventBus.shared.containerChanges()) { _ in Task { await load() } }
    }

    /// 保存为快照模板：优先用 compose config 展开 ${VAR} 成当前实值，
    /// 部署该模板即可一键还原；展开失败时降级存原始 yml 并在结果里说明。
    private func saveTemplate() async {
        let name = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let result = await service.renderComposeConfig(path: project.primaryConfigFile, project: project.name)
        switch result {
        case .success(let snapshot):
            templateStore.save(name: name, yaml: snapshot)
            saveNote = L10n.t("Template saved as a snapshot with variables resolved. Deploying it recreates the current setup.")
        case .failure:
            // 展开失败（如配置有语法问题）：仍存原始 yml，保证不丢内容，并如实告知。
            templateStore.save(name: name, yaml: yaml)
            saveNote = L10n.t("Could not resolve variables; saved the original configuration instead.")
        }
        templateSaved = true
    }

    private func load() async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        let cfg = project.primaryConfigFile
        guard !cfg.isEmpty else {
            loadError = L10n.t("Compose config file path is unavailable")
            return
        }
        async let servicesTask = service.fetchComposeServices(configFile: cfg, project: project.name)
        async let yamlTask = service.fetchComposeFileContent(path: cfg)
        let servicesResult = await servicesTask
        let yamlResult = await yamlTask
        switch servicesResult {
        case .success(let list): services = list
        case .failure(let e): loadError = e.localizedDescription
        }
        if case .success(let text) = yamlResult { yaml = text }
    }

    private func openContainer(_ svc: ComposeService) {
        guard !svc.id.isEmpty else { return }
        ModuleCoordinator.shared.openContainerDetail(id: svc.id, title: svc.serviceName.isEmpty ? svc.containerName : svc.serviceName)
    }
}

// MARK: - 编排图形化编辑器（t1.100）

/// 把 `docker compose config --format json` 解析成表单，改完写回并 up -d。
/// 只管常见字段（镜像/重启/端口/挂载/环境变量/网络）；healthcheck、deploy 等复杂项
/// 原样保留在 JSON 字典里、仅只读列出，绝不改写——"复杂项留 yml 不碰"铁律。
/// 写回只替换认识字段，其余键原样保留，保存走 config -q 校验 + up -d。
/// - focusService 非 nil 时只显示并写回该 service（容器详情页编辑单个编排容器用）；
///   其余 service 在 root 里原样保留，不受影响。
struct ComposeVisualEditorView: View {
    let configPath: String
    let projectName: String
    /// 指定时只编辑该 service；nil 表示整份编排（整份入口已从编排页移除，仅保留兼容）。
    var focusService: String? = nil
    let onDeployed: () async -> Void

    private let service = DockerService.shared
    @State private var forms: [ComposeServiceForm] = []
    /// 解析出的完整 JSON 字典：写回时作为基底，保证未知字段不丢。
    @State private var root: [String: Any] = [:]
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var loadError: String?
    @State private var saveError: String?
    @State private var showSaveConfirm = false

    var body: some View {
        Group {
            if isLoading {
                ProgressView(L10n.t("Loading compose config…"))
            } else if let loadError {
                ContentUnavailableView {
                    Label(L10n.t("Could not load"), systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadError)
                } actions: {
                    Button(L10n.t("Retry")) { Task { await load() } }
                }
            } else {
                Form {
                    Section {
                        if focusService != nil {
                            Text(L10n.t("Only this service is edited. Other services in the project are left untouched."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(L10n.t("Variables are resolved to current values and comments are not kept when saving. Advanced settings (healthcheck, deploy, etc.) stay in the file and are not changed here."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } header: {
                        Label(L10n.t("Before you edit"), systemImage: "info.circle")
                    }

                    ForEach($forms) { $form in
                        serviceSection($form)
                    }

                    if let saveError {
                        Section {
                            Label(saveError, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red).font(.caption)
                        }
                    }
                }
            }
        }
        .navigationTitle(focusService.map { L10n.f("Edit service - %@", String(describing: $0)) } ?? L10n.t("Visual editor"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .toolbar {
            // 同一 toolbar 内按声明顺序排布：⋯ 在前、⌄ 收起在最右，与全 App 弹层一致。
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { Task { await load() } } label: {
                        Label(L10n.t("Reload"), systemImage: "arrow.clockwise")
                    }
                    Button { showSaveConfirm = true } label: {
                        Label(L10n.t("Save and redeploy"), systemImage: "checkmark")
                    }
                    .disabled(isSaving || forms.isEmpty)
                } label: {
                    Image(systemName: "ellipsis")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                DismissChevronButton()
            }
        }
        .confirmationDialog(L10n.t("Save and redeploy?"), isPresented: $showSaveConfirm) {
            Button(L10n.t("Save and redeploy"), role: .destructive) { Task { await save() } }
            Button(L10n.t("Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.t("Containers will be recreated according to the new config. Unchanged settings are preserved."))
        }
    }

    @ViewBuilder
    private func serviceSection(_ form: Binding<ComposeServiceForm>) -> some View {
        Section {
            TextField(L10n.t("Image"), text: form.image)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Picker(L10n.t("Restart Policy"), selection: form.restart) {
                Text("no").tag("no")
                Text("always").tag("always")
                Text("unless-stopped").tag("unless-stopped")
                Text("on-failure").tag("on-failure")
            }

            // 端口
            ForEach(form.ports) { $port in
                HStack(spacing: 8) {
                    TextField(L10n.t("Host"), text: $port.host).frame(maxWidth: 90)
                    Text(":").foregroundStyle(.secondary)
                    TextField(L10n.t("Container"), text: $port.container).frame(maxWidth: 90)
                    Picker("", selection: $port.proto) {
                        Text("tcp").tag("tcp")
                        Text("udp").tag("udp")
                    }.frame(width: 80)
                }
            }
            .onDelete { idxSet in
                var arr = form.ports.wrappedValue
                arr.remove(atOffsets: idxSet)
                form.ports.wrappedValue = arr
            }
            Button {
                var arr = form.ports.wrappedValue
                arr.append(.init())
                form.ports.wrappedValue = arr
            } label: {
                Label(L10n.t("Add port"), systemImage: "plus")
            }

            // 挂载
            ForEach(form.mounts) { $mount in
                VStack(alignment: .leading, spacing: 4) {
                    TextField(L10n.t("Host path"), text: $mount.source)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField(L10n.t("Container path"), text: $mount.target)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Toggle(L10n.t("Read only"), isOn: $mount.readOnly)
                }
            }
            .onDelete { idxSet in
                var arr = form.mounts.wrappedValue
                arr.remove(atOffsets: idxSet)
                form.mounts.wrappedValue = arr
            }
            Button {
                var arr = form.mounts.wrappedValue
                arr.append(.init())
                form.mounts.wrappedValue = arr
            } label: {
                Label(L10n.t("Add mount"), systemImage: "plus")
            }

            // 环境变量
            ForEach(form.env) { $item in
                HStack(spacing: 8) {
                    TextField("KEY", text: $item.key).frame(maxWidth: 110)
                    TextField("VALUE", text: $item.value)
                }
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            .onDelete { idxSet in
                var arr = form.env.wrappedValue
                arr.remove(atOffsets: idxSet)
                form.env.wrappedValue = arr
            }
            Button {
                var arr = form.env.wrappedValue
                arr.append(.init())
                form.env.wrappedValue = arr
            } label: {
                Label(L10n.t("Add variable"), systemImage: "plus")
            }

            // 网络（可选）
            TextField(L10n.t("Network (blank = keep existing)"), text: form.network)
                .textInputAutocapitalization(.never).autocorrectionDisabled()

            // 复杂项只读列出
            if !form.complexKeys.wrappedValue.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.t("Advanced settings kept unchanged:"))
                        .font(.caption.weight(.semibold))
                    Text(form.complexKeys.wrappedValue.joined(separator: ", "))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        } header: {
            HStack {
                Image(systemName: "square.stack.3d.up")
                Text(form.name.wrappedValue)
            }
        }
    }

    private func load() async {
        isLoading = true
        loadError = nil
        saveError = nil
        defer { isLoading = false }
        switch await service.fetchComposeConfigJSON(path: configPath, project: projectName) {
        case .success(let data):
            switch ComposeConfigForm.parse(data) {
            case .success(let (parsed, rootDict)):
                // root 始终保留完整配置：写回时只替换 forms 里的 service，其余原样保留。
                root = rootDict
                if let focus = focusService {
                    let matched = parsed.filter { $0.name == focus }
                    if matched.isEmpty {
                        loadError = L10n.f("Service \"%@\" was not found in this compose project.", String(describing: focus))
                    } else {
                        forms = matched
                    }
                } else {
                    forms = parsed
                }
            case .failure(let e):
                loadError = e.localizedDescription
            }
        case .failure(let e):
            loadError = e.localizedDescription
        }
    }

    private func save() async {
        isSaving = true
        saveError = nil
        defer { isSaving = false }
        switch ComposeConfigForm.apply(forms, to: root) {
        case .failure(let e):
            saveError = e.localizedDescription
            return
        case .success(let data):
            switch await service.saveComposeConfigJSON(path: configPath, project: projectName, json: data) {
            case .success:
                await onDeployed()
            case .failure(let e):
                saveError = e.localizedDescription
            }
        }
    }
}
