import UIKit

class Card: UICollectionViewCell {
  let image = UIImageView(), title = label(27, .semibold),
    artist = label(22, .regular, mutedText)
  private let playingBadge = UIView()
  private let playingIcon = UIImageView()
  private var itemURI = ""
  private var isArtist = false
  var task: Task<Void, Never>?

  override init(frame: CGRect) {
    super.init(frame: frame)
    image.clipsToBounds = true
    image.layer.cornerRadius = 20
    image.layer.cornerCurve = .continuous
    image.backgroundColor = mutedText.withAlphaComponent(0.14)
    image.tintColor = mint
    layer.shadowColor = UIColor.black.cgColor
    layer.shadowRadius = 10
    layer.shadowOffset = CGSize(width: 0, height: 6)
    layer.shadowOpacity = 0.16

    playingBadge.layer.cornerRadius = 17
    playingBadge.layer.cornerCurve = .continuous
    playingBadge.backgroundColor = UIColor(hex: 0x0a0c1c).withAlphaComponent(0.76)
    playingBadge.layer.borderWidth = 1
    playingBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
    playingBadge.isHidden = true
    playingIcon.image = UIImage(
      systemName: "waveform",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .bold))
    playingIcon.tintColor = mint
    playingIcon.contentMode = .center
    playingBadge.addSubview(playingIcon)
    image.addSubview(playingBadge)

    for v in [image, title, artist] { contentView.addSubview(v) }
  }
  required init?(coder: NSCoder) { fatalError() }

  override func prepareForReuse() {
    super.prepareForReuse()
    task?.cancel()
    task = nil
    itemURI = ""
    isArtist = false
    playingBadge.isHidden = true
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    image.layer.borderColor = mint.resolvedColor(with: traitCollection).cgColor
    let w = bounds.width
    let radius: CGFloat = isArtist ? w / 2 : 20
    image.frame = CGRect(x: 0, y: 0, width: w, height: w)
    image.layer.cornerRadius = radius
    layer.shadowPath = UIBezierPath(roundedRect: image.frame, cornerRadius: radius).cgPath
    playingBadge.frame = CGRect(x: w - 46, y: w - 46, width: 34, height: 34)
    playingIcon.frame = playingBadge.bounds
    title.frame = CGRect(x: 0, y: w + 10, width: w, height: 34)
    artist.frame = CGRect(x: 0, y: w + 45, width: w, height: 28)
  }

  func set(_ item: Media) {
    task?.cancel()
    itemURI = item.uri
    isArtist = item.kind == "artist"
    title.text = item.name
    title.textAlignment = isArtist ? .center : .left
    artist.text = isArtist ? "歌手" : item.artist
    artist.textAlignment = isArtist ? .center : .left
    refreshPlayingState()
    setNeedsLayout()

    let placeholderSymbol = isArtist ? "person.fill" : "music.note"
    image.contentMode = .center
    image.image = UIImage(
      systemName: placeholderSymbol,
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 54))
    task = Task { [weak self] in
      guard let music = Player.main.music, let cover = await music.artwork(item), !Task.isCancelled
      else { return }
      guard let self else { return }
      UIView.transition(
        with: self.image,
        duration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.22,
        options: .transitionCrossDissolve
      ) {
        self.image.contentMode = .scaleAspectFill
        self.image.image = cover
      }
    }
  }

  func refreshPlayingState() {
    let active = !itemURI.isEmpty && Player.main.current?.uri == itemURI
    playingBadge.isHidden = !active
    title.textColor = (isFocused || active) ? mint : paperText
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    coordinator.addCoordinatedAnimations {
      self.transform = self.isFocused ? CGAffineTransform(scaleX: 1.07, y: 1.07) : .identity
      self.layer.shadowOpacity = self.isFocused ? 0.38 : 0.16
      self.layer.shadowRadius = self.isFocused ? 26 : 10
      self.layer.shadowOffset = self.isFocused ? CGSize(width: 0, height: 18) : CGSize(width: 0, height: 6)
      self.image.layer.borderWidth = self.isFocused ? 3.5 : 0
      self.refreshPlayingState()
    }
  }
}

/// Full-width track row used inside album, playlist, and artist detail views.
private final class TrackRowCell: UICollectionViewCell {
  private let bg = UIView()
  private let indexLabel = label(22, .semibold, mutedText)
  private let waveIcon = UIImageView()
  private let thumb = UIImageView()
  private let titleLabel = label(27, .semibold)
  private let subtitleLabel = label(21, .regular, mutedText)
  private let durationLabel = label(22, .medium, mutedText)
  private var itemURI = ""
  private var task: Task<Void, Never>?

  override init(frame: CGRect) {
    super.init(frame: frame)
    bg.layer.cornerRadius = 18
    bg.layer.cornerCurve = .continuous
    bg.layer.borderWidth = 1
    contentView.addSubview(bg)

    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOffset = CGSize(width: 0, height: 10)
    layer.shadowRadius = 18
    layer.shadowOpacity = 0

    indexLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
    indexLabel.textAlignment = .center
    bg.addSubview(indexLabel)

    waveIcon.image = UIImage(
      systemName: "waveform",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .bold))
    waveIcon.contentMode = .center
    waveIcon.isHidden = true
    bg.addSubview(waveIcon)

    thumb.layer.cornerRadius = 10
    thumb.layer.cornerCurve = .continuous
    thumb.clipsToBounds = true
    thumb.contentMode = .scaleAspectFill
    thumb.backgroundColor = mutedText.withAlphaComponent(0.14)
    thumb.tintColor = mint
    bg.addSubview(thumb)

    bg.addSubview(titleLabel)
    bg.addSubview(subtitleLabel)

    durationLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .medium)
    durationLabel.textAlignment = .right
    bg.addSubview(durationLabel)

    registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (c: TrackRowCell, _: UITraitCollection) in c.refreshAppearance()
    }
    refreshAppearance()
  }
  required init?(coder: NSCoder) { fatalError() }

  override func prepareForReuse() {
    super.prepareForReuse()
    task?.cancel()
    task = nil
    itemURI = ""
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    bg.frame = bounds
    layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 18).cgPath
    let h = bounds.height
    indexLabel.frame = CGRect(x: 16, y: 0, width: 46, height: h)
    waveIcon.frame = indexLabel.frame
    thumb.frame = CGRect(x: 72, y: (h - 56) / 2, width: 56, height: 56)
    let durW: CGFloat = 96
    let textX: CGFloat = 148
    let textW = max(160, bounds.width - textX - durW - 36)
    if subtitleLabel.text?.isEmpty == false {
      titleLabel.frame = CGRect(x: textX, y: 14, width: textW, height: 34)
      subtitleLabel.frame = CGRect(x: textX, y: 49, width: textW, height: 26)
    } else {
      titleLabel.frame = CGRect(x: textX, y: 0, width: textW, height: h)
      subtitleLabel.frame = .zero
    }
    durationLabel.frame = CGRect(x: bounds.width - durW - 26, y: 0, width: durW, height: h)
  }

  func configure(_ item: Media, index: Int) {
    task?.cancel()
    itemURI = item.uri
    indexLabel.text = String(format: "%02d", index + 1)
    titleLabel.text = item.name
    if let album = item.albumName, album != item.name, !item.artist.isEmpty {
      subtitleLabel.text = "\(item.artist)  ·  \(album)"
    } else {
      subtitleLabel.text = item.artist
    }
    durationLabel.text = item.duration.map(formatClock)
    thumb.contentMode = .center
    thumb.image = UIImage(
      systemName: "music.note", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22))
    task = Task { [weak self] in
      guard let music = Player.main.music, let cover = await music.artwork(item, size: 256),
        !Task.isCancelled
      else { return }
      self?.thumb.contentMode = .scaleAspectFill
      self?.thumb.image = cover
    }
    refreshAppearance()
    setNeedsLayout()
  }

  func refreshAppearance() {
    let dark = traitCollection.userInterfaceStyle == .dark
    let playing = !itemURI.isEmpty && Player.main.current?.uri == itemURI
    indexLabel.isHidden = playing
    waveIcon.isHidden = !playing

    if isFocused {
      bg.backgroundColor = dark ? UIColor.white : UIColor(hex: 0x16152e)
      bg.layer.borderColor = (dark ? UIColor.white : UIColor(hex: 0x16152e)).cgColor
      let primaryFg = dark ? UIColor(hex: 0x090b18) : UIColor.white
      let secondaryFg =
        dark ? UIColor(hex: 0x3b3d54) : UIColor.white.withAlphaComponent(0.75)
      titleLabel.textColor = primaryFg
      subtitleLabel.textColor = secondaryFg
      indexLabel.textColor = secondaryFg
      durationLabel.textColor = secondaryFg
      waveIcon.tintColor = dark ? UIColor(hex: 0x5434ce) : UIColor(hex: 0x94ffdc)
    } else {
      bg.backgroundColor =
        playing
        ? mint.withAlphaComponent(dark ? 0.14 : 0.10)
        : (dark
          ? UIColor.white.withAlphaComponent(0.05)
          : UIColor(hex: 0x16152e).withAlphaComponent(0.04))
      bg.layer.borderColor =
        playing
        ? mint.withAlphaComponent(dark ? 0.36 : 0.28).cgColor
        : (dark
          ? UIColor.white.withAlphaComponent(0.07).cgColor
          : UIColor(hex: 0x16152e).withAlphaComponent(0.06).cgColor)
      titleLabel.textColor = playing ? mint : paperText
      subtitleLabel.textColor = mutedText
      indexLabel.textColor = mutedText
      durationLabel.textColor = mutedText
      waveIcon.tintColor = mint
    }
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    coordinator.addCoordinatedAnimations {
      self.transform = self.isFocused ? CGAffineTransform(scaleX: 1.02, y: 1.02) : .identity
      self.layer.shadowOpacity = self.isFocused ? 0.26 : 0
      self.refreshAppearance()
    }
  }
}

class RowTitle: UICollectionReusableView {
  let title = label(32, .bold)
  let count = label(20, .medium, mutedText)
  override init(frame: CGRect) {
    super.init(frame: frame)
    addSubview(title)
    addSubview(count)
  }
  required init?(coder: NSCoder) { fatalError() }
  override func layoutSubviews() {
    super.layoutSubviews()
    let titleW = min(bounds.width - 140, ceil(title.intrinsicContentSize.width))
    title.frame = CGRect(x: 0, y: 0, width: titleW, height: bounds.height)
    count.frame = CGRect(
      x: title.frame.maxX + 14, y: 6, width: max(0, bounds.width - title.frame.maxX - 14),
      height: bounds.height - 6)
  }
}

/// Interactive right-side capsule in the compact Home header:
/// jumps straight back to Now Playing when a track is loaded,
/// or starts shuffling "猜你喜欢" when idle.
private final class HomeActionPill: UIButton {
  private let bg = UIView()
  private let thumb = UIImageView()
  private let kicker = label(15, .semibold, mint)
  private let heading = label(22, .semibold)
  private let chevron = UIImageView()
  private var showingNowPlaying = false

  init(action: @escaping () -> Void) {
    super.init(frame: .zero)
    bg.isUserInteractionEnabled = false
    bg.layer.cornerRadius = 35
    bg.layer.cornerCurve = .continuous
    bg.layer.borderWidth = 1
    addSubview(bg)

    thumb.isUserInteractionEnabled = false
    thumb.layer.cornerRadius = 14
    thumb.layer.cornerCurve = .continuous
    thumb.clipsToBounds = true
    thumb.contentMode = .center
    bg.addSubview(thumb)

    kicker.isUserInteractionEnabled = false
    heading.isUserInteractionEnabled = false
    bg.addSubview(kicker)
    bg.addSubview(heading)

    chevron.isUserInteractionEnabled = false
    chevron.contentMode = .center
    chevron.image = UIImage(
      systemName: "chevron.right",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold))
    bg.addSubview(chevron)

    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOffset = CGSize(width: 0, height: 10)
    layer.shadowRadius = 20
    layer.shadowOpacity = 0

    addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (p: HomeActionPill, _: UITraitCollection) in p.refreshAppearance()
    }
    refresh(current: nil, cover: nil)
  }
  required init?(coder: NSCoder) { fatalError() }

  func refresh(current: Media?, cover: UIImage?) {
    showingNowPlaying = current != nil
    if let current {
      kicker.text = Player.main.playing ? "正在播放" : "已暂停"
      heading.text = current.name
      if let cover {
        thumb.contentMode = .scaleAspectFill
        thumb.image = cover
      } else {
        thumb.contentMode = .center
        thumb.image = UIImage(
          systemName: "waveform",
          withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .bold))
      }
      accessibilityLabel = "\(kicker.text ?? "正在播放") \(current.name)"
    } else {
      kicker.text = "猜你喜欢"
      heading.text = "一键随听"
      thumb.contentMode = .center
      thumb.image = UIImage(
        systemName: "shuffle",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .bold))
      accessibilityLabel = "一键随听，从猜你喜欢随机开播"
    }
    refreshAppearance()
    setNeedsLayout()
  }

  func preferredWidth(maxWidth: CGFloat = 430) -> CGFloat {
    let textW = max(
      ceil(kicker.intrinsicContentSize.width),
      ceil(heading.intrinsicContentSize.width))
    return min(maxWidth, max(248, 74 + textW + 46))
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    bg.frame = bounds
    let r = bounds.height / 2
    bg.layer.cornerRadius = r
    layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: r).cgPath
    let thumbSize: CGFloat = 48
    thumb.frame = CGRect(x: 11, y: (bounds.height - thumbSize) / 2, width: thumbSize, height: thumbSize)
    thumb.layer.cornerRadius = showingNowPlaying ? 13 : thumbSize / 2
    let textX: CGFloat = 72
    let textW = max(80, bounds.width - textX - 42)
    kicker.frame = CGRect(x: textX, y: 12, width: textW, height: 20)
    heading.frame = CGRect(x: textX, y: 31, width: textW, height: 28)
    chevron.frame = CGRect(x: bounds.width - 34, y: (bounds.height - 24) / 2, width: 20, height: 24)
  }

  func refreshAppearance() {
    let dark = traitCollection.userInterfaceStyle == .dark
    if isFocused {
      bg.backgroundColor = dark ? UIColor.white : UIColor(hex: 0x16152e)
      bg.layer.borderColor = (dark ? UIColor.white : UIColor(hex: 0x16152e)).cgColor
      let fg = dark ? UIColor(hex: 0x090b18) : UIColor.white
      heading.textColor = fg
      kicker.textColor = dark ? UIColor(hex: 0x5434ce) : UIColor(hex: 0x94ffdc)
      chevron.tintColor = fg.withAlphaComponent(0.75)
      thumb.backgroundColor =
        showingNowPlaying
        ? UIColor.black.withAlphaComponent(0.08)
        : (dark ? UIColor(hex: 0x5434ce).withAlphaComponent(0.14) : UIColor.white.withAlphaComponent(0.18))
      thumb.tintColor = dark ? UIColor(hex: 0x5434ce) : UIColor(hex: 0x94ffdc)
    } else {
      bg.backgroundColor =
        dark
        ? UIColor.white.withAlphaComponent(0.09)
        : UIColor(hex: 0x16152e).withAlphaComponent(0.06)
      bg.layer.borderColor =
        dark
        ? UIColor.white.withAlphaComponent(0.16).cgColor
        : UIColor(hex: 0x16152e).withAlphaComponent(0.10).cgColor
      heading.textColor = paperText
      kicker.textColor = mint
      chevron.tintColor = mutedText
      thumb.backgroundColor =
        showingNowPlaying
        ? mutedText.withAlphaComponent(0.16)
        : mint.withAlphaComponent(dark ? 0.20 : 0.14)
      thumb.tintColor = mint
    }
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    coordinator.addCoordinatedAnimations {
      self.transform = self.isFocused ? CGAffineTransform(scaleX: 1.05, y: 1.05) : .identity
      self.layer.shadowOpacity = self.isFocused ? 0.30 : 0
      self.refreshAppearance()
    }
  }
}

class Browser: Screen, UICollectionViewDataSource, UICollectionViewDelegate, UITextFieldDelegate {
  let brand = Brand()
  private let greeting = label(40, .bold)
  let date = label(22, .medium, mutedText)
  private var homePill: HomeActionPill?
  private let headerFocusGuide = UIFocusGuide()
  private let ambientWash = CAGradientLayer()
  private var ambientColor: UIColor?
  private var ambientKey = ""
  private var ambientTask: Task<Void, Never>?

  let page: String
  var focusItem: Media?
  var rows = [Shelf]()
  var collection: UICollectionView!
  let message = label(30, .medium, mutedText), query = field("搜索歌曲、歌手、专辑和歌单")
  private let stateIcon = UIImageView()
  private let spinner = UIActivityIndicatorView(style: .large)
  var running: Task<Void, Never>?
  var loaded = false
  var lastFetch = Date.distantPast

  // Detail page left-side header panel
  private var detailPanel: UIView?
  private let detailCoverShadow = UIView()
  private let detailCover = UIImageView()
  private let detailBadge = label(22, .bold, mint)
  private let detailTitle = label(42, .bold)
  private let detailMeta = label(24, .medium, mutedText)
  private var detailActions: UIStackView?
  private var detailCoverTask: Task<Void, Never>?

  override var preferredFocusEnvironments: [UIFocusEnvironment] {
    if page == "home", let homePill, homePill.isEnabled { return [homePill] }
    if let collection, !rows.isEmpty { return [collection] }
    return super.preferredFocusEnvironments
  }

  init(_ page: String = "home", _ item: Media? = nil) {
    self.page = page
    focusItem = item
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { fatalError() }

  override func refreshTheme() {
    super.refreshTheme()
    if page == "home" { applyAmbientWash(animated: false) }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    if page == "home" {
      ambientWash.startPoint = CGPoint(x: 0.15, y: 0.0)
      ambientWash.endPoint = CGPoint(x: 0.85, y: 0.95)
      ambientWash.locations = [0, 0.52, 1]
      view.layer.insertSublayer(ambientWash, above: gradient)
      applyAmbientWash(animated: false)

      view.addSubview(brand)
      view.addSubview(greeting)
      view.addSubview(date)

      let pill = HomeActionPill { [weak self] in self?.handleHomePill() }
      view.addSubview(pill)
      homePill = pill

      // Span the left/middle of the header row so pressing Down from any TabBar item
      // or Up from any first-row card routes cleanly to the Home quick pill.
      headerFocusGuide.preferredFocusEnvironments = [pill]
      view.addLayoutGuide(headerFocusGuide)
    } else if page == "detail", let item = focusItem {
      setupDetailPanel(for: item)
    }

    let layout = UICollectionViewCompositionalLayout { [weak self] section, env in
      if self?.page == "detail" {
        let size = NSCollectionLayoutSize(
          widthDimension: .fractionalWidth(1), heightDimension: .absolute(90))
        let item = NSCollectionLayoutItem(layoutSize: size)
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: size, subitems: [item])
        let s = NSCollectionLayoutSection(group: group)
        s.interGroupSpacing = 10
        s.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 16, bottom: 72, trailing: 92)
        return s
      }
      let size = NSCollectionLayoutSize(
        widthDimension: .absolute(260), heightDimension: .absolute(336))
      let item = NSCollectionLayoutItem(layoutSize: size)
      let group = NSCollectionLayoutGroup.horizontal(layoutSize: size, subitems: [item])
      group.interItemSpacing = .fixed(32)
      let s = NSCollectionLayoutSection(group: group)
      s.orthogonalScrollingBehavior = .continuousGroupLeadingBoundary
      s.interGroupSpacing = 32
      s.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 92, bottom: 20, trailing: 92)
      let h = NSCollectionLayoutBoundarySupplementaryItem(
        layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .absolute(46)),
        elementKind: "title", alignment: .top)
      s.boundarySupplementaryItems = [h]
      return s
    }

    collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    collection.backgroundColor = .clear
    collection.dataSource = self
    collection.delegate = self
    collection.contentInsetAdjustmentBehavior = .never
    collection.remembersLastFocusedIndexPath = true
    collection.register(Card.self, forCellWithReuseIdentifier: "card")
    collection.register(TrackRowCell.self, forCellWithReuseIdentifier: "track")
    collection.register(
      RowTitle.self, forSupplementaryViewOfKind: "title", withReuseIdentifier: "title")
    view.addSubview(collection)
    stateIcon.contentMode = .scaleAspectFit
    stateIcon.tintColor = mutedText.withAlphaComponent(0.55)
    stateIcon.isHidden = true
    view.addSubview(stateIcon)
    spinner.color = mint
    spinner.hidesWhenStopped = true
    view.addSubview(spinner)
    view.addSubview(message)
    message.textAlignment = .center
    message.numberOfLines = 3
    if page == "search" {
      query.delegate = self
      query.returnKeyType = .search
      view.addSubview(query)
      query.addTarget(self, action: #selector(search), for: .editingDidEnd)
      showEmptyState(symbol: "magnifyingglass", text: "输入歌名、歌手、专辑或歌单开始搜索")
    }
  }

  private func setupDetailPanel(for item: Media) {
    let panel = UIView()
    view.addSubview(panel)
    detailPanel = panel

    detailCoverShadow.layer.shadowColor = UIColor.black.cgColor
    detailCoverShadow.layer.shadowOpacity = 0.36
    detailCoverShadow.layer.shadowRadius = 30
    detailCoverShadow.layer.shadowOffset = CGSize(width: 0, height: 18)
    panel.addSubview(detailCoverShadow)

    detailCover.layer.cornerRadius = 26
    detailCover.layer.cornerCurve = .continuous
    detailCover.clipsToBounds = true
    detailCover.backgroundColor = mutedText.withAlphaComponent(0.14)
    detailCover.tintColor = mint
    detailCover.contentMode = .center
    detailCover.image = UIImage(
      systemName: "music.note", withConfiguration: UIImage.SymbolConfiguration(pointSize: 88))
    detailCoverShadow.addSubview(detailCover)

    detailBadge.text = ["album": "专辑", "playlist": "歌单", "artist": "歌手"][item.kind] ?? "合集"
    detailTitle.text = item.name
    detailTitle.numberOfLines = 2
    detailTitle.adjustsFontSizeToFitWidth = true
    detailTitle.minimumScaleFactor = 0.72
    detailMeta.text = item.artist
    detailMeta.numberOfLines = 2

    let playAll = PillButton("播放全部", symbol: "play.fill", tone: .primary) { [weak self] in
      self?.playDetail(shuffled: false)
    }
    let shuffleAll = PillButton("随机播放", symbol: "shuffle", tone: .secondary) { [weak self] in
      self?.playDetail(shuffled: true)
    }
    let actions = stack([playAll, shuffleAll], 16, .horizontal)
    actions.distribution = .fillEqually
    detailActions = actions

    [detailBadge, detailTitle, detailMeta, actions].forEach { panel.addSubview($0) }

    detailCoverTask = Task { [weak self] in
      guard let music = Player.main.music, let image = await music.artwork(item, size: 1024),
        !Task.isCancelled
      else { return }
      self?.detailCover.contentMode = .scaleAspectFill
      self?.detailCover.image = image
    }
  }

  private func playDetail(shuffled: Bool) {
    guard let tracks = rows.first?.items, !tracks.isEmpty else { return }
    Player.main.mode = shuffled ? 1 : 0
    let startIndex = shuffled ? Int.random(in: 0..<tracks.count) : 0
    Player.main.select(tracks, at: startIndex)
    App.current.showNowPlaying()
  }

  private func updateDetailSummary() {
    guard page == "detail", let item = focusItem else { return }
    let tracks = rows.first?.items ?? []
    var parts = [String]()
    if !item.artist.isEmpty && item.artist != item.name { parts.append(item.artist) }
    if !tracks.isEmpty {
      parts.append("\(tracks.count) 首歌曲")
      let totalSeconds = tracks.compactMap(\.duration).reduce(0, +)
      if totalSeconds >= 60 {
        parts.append("\(Int(round(totalSeconds / 60))) 分钟")
      }
    }
    detailMeta.text = parts.joined(separator: "  ·  ")
    view.setNeedsLayout()
  }

  private func applyAmbientWash(animated: Bool) {
    let dark = traitCollection.userInterfaceStyle == .dark
    let tint = (ambientColor ?? UIColor(hex: dark ? 0x6f5be8 : 0x8b7be8)).vibrantAccent
    let colors = [
      tint.withAlphaComponent(dark ? 0.30 : 0.16).cgColor,
      tint.withAlphaComponent(dark ? 0.08 : 0.05).cgColor,
      UIColor.clear.cgColor,
    ]
    if animated && !UIAccessibility.isReduceMotionEnabled {
      let anim = CABasicAnimation(keyPath: "colors")
      anim.fromValue = ambientWash.presentation()?.colors ?? ambientWash.colors
      anim.toValue = colors
      anim.duration = 0.55
      anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      ambientWash.add(anim, forKey: "wash")
    }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    ambientWash.colors = colors
    CATransaction.commit()
  }

  private func updateAmbient(for media: Media) {
    guard page == "home" else { return }
    let identity = media.uri.isEmpty ? media.name : media.uri
    guard ambientKey != identity else { return }
    ambientKey = identity
    ambientTask?.cancel()
    ambientTask = Task { [weak self] in
      guard let music = Player.main.music, let image = await music.artwork(media),
        !Task.isCancelled
      else { return }
      self?.ambientColor = image.sampleColor
      self?.applyAmbientWash(animated: true)
    }
  }

  private func showEmptyState(symbol: String?, text: String?, loading: Bool = false) {
    if loading {
      stateIcon.isHidden = true
      spinner.startAnimating()
    } else {
      spinner.stopAnimating()
      if let symbol {
        stateIcon.image = UIImage(
          systemName: symbol,
          withConfiguration: UIImage.SymbolConfiguration(pointSize: 56, weight: .light))
        stateIcon.isHidden = false
      } else {
        stateIcon.isHidden = true
      }
    }
    message.text = text
  }

  private func handleHomePill() {
    if Player.main.current != nil {
      App.current.showNowPlaying()
      return
    }
    // Start shuffling the first shelf containing playable tracks (preferring "猜你喜欢")
    let trackShelf = rows.first { $0.items.contains(where: { $0.kind == "track" }) }
    guard let tracks = trackShelf?.items.filter({ $0.kind == "track" }), !tracks.isEmpty else {
      return
    }
    Player.main.mode = 1
    Player.main.select(tracks, at: Int.random(in: 0..<tracks.count), feed: trackShelf?.feed)
    App.current.showNowPlaying()
  }

  private func updateHomeHeaderText() {
    let now = Date()
    let hour = Calendar.current.component(.hour, from: now)
    switch hour {
    case 5..<11: greeting.text = "早上好"
    case 11..<14: greeting.text = "中午好"
    case 14..<18: greeting.text = "下午好"
    case 18..<23: greeting.text = "晚上好"
    default: greeting.text = "夜深了"
    }
    let format = DateFormatter()
    format.locale = Locale(identifier: "zh_CN")
    format.dateFormat = "M 月 d 日  EEEE"
    date.text = "·  " + format.string(from: now)
    homePill?.refresh(current: Player.main.current, cover: Player.main.cover)
    view.setNeedsLayout()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let inset: CGFloat = 92
    let top = max(view.safeAreaInsets.top, 120) + 12
    ambientWash.frame = view.bounds
    brand.frame = CGRect(x: inset, y: 56, width: 195, height: 52)
    query.frame = CGRect(x: inset, y: top, width: view.bounds.width - inset * 2, height: 78)

    if page == "home" {
      let headerY = top + 2
      let greetW = ceil(greeting.intrinsicContentSize.width)
      greeting.frame = CGRect(x: inset, y: headerY, width: greetW, height: 68)
      let dateX = greeting.frame.maxX + 18
      date.frame = CGRect(x: dateX, y: headerY + 6, width: 320, height: 62)

      if let pill = homePill {
        let pillW = pill.preferredWidth(maxWidth: 440)
        pill.frame = CGRect(x: view.bounds.width - inset - pillW, y: headerY, width: pillW, height: 70)
        updateHeaderFocusGuide(inset: inset, headerY: headerY, pillMinX: pill.frame.minX)
      }

      let y = headerY + 86
      collection.frame = CGRect(x: 0, y: y, width: view.bounds.width, height: view.bounds.height - y)
      layoutStateOverlay(in: collection.frame)
    } else if page == "detail", let panel = detailPanel {
      let panelW: CGFloat = 440
      let panelTop = top + 12
      panel.frame = CGRect(
        x: inset, y: panelTop, width: panelW, height: view.bounds.height - panelTop - 60)
      detailCoverShadow.frame = CGRect(x: 0, y: 0, width: panelW, height: panelW)
      detailCoverShadow.layer.shadowPath = UIBezierPath(
        roundedRect: detailCoverShadow.bounds, cornerRadius: 26
      ).cgPath
      detailCover.frame = detailCoverShadow.bounds
      detailBadge.frame = CGRect(x: 0, y: panelW + 22, width: panelW, height: 28)
      let titleH = min(
        106, ceil(detailTitle.sizeThatFits(CGSize(width: panelW, height: 106)).height))
      detailTitle.frame = CGRect(x: 0, y: panelW + 54, width: panelW, height: max(48, titleH))
      let metaY = detailTitle.frame.maxY + 10
      let metaH = min(
        64, ceil(detailMeta.sizeThatFits(CGSize(width: panelW, height: 64)).height))
      detailMeta.frame = CGRect(x: 0, y: metaY, width: panelW, height: max(30, metaH))
      detailActions?.frame = CGRect(
        x: 0, y: detailMeta.frame.maxY + 24, width: panelW, height: 72)

      let listX = inset + panelW + 54
      collection.frame = CGRect(
        x: listX, y: panelTop, width: view.bounds.width - listX,
        height: view.bounds.height - panelTop)
      layoutStateOverlay(in: collection.frame)
    } else {
      let y = top + (page == "search" ? 107 : 0)
      collection.frame = CGRect(x: 0, y: y, width: view.bounds.width, height: view.bounds.height - y)
      layoutStateOverlay(in: collection.frame)
    }
  }

  private var headerGuideConstraints = [NSLayoutConstraint]()

  private func updateHeaderFocusGuide(inset: CGFloat, headerY: CGFloat, pillMinX: CGFloat) {
    NSLayoutConstraint.deactivate(headerGuideConstraints)
    let guideW = max(120, pillMinX - inset - 12)
    headerGuideConstraints = [
      headerFocusGuide.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: inset),
      headerFocusGuide.topAnchor.constraint(equalTo: view.topAnchor, constant: headerY),
      headerFocusGuide.widthAnchor.constraint(equalToConstant: guideW),
      headerFocusGuide.heightAnchor.constraint(equalToConstant: 70),
    ]
    NSLayoutConstraint.activate(headerGuideConstraints)
  }

  private func layoutStateOverlay(in area: CGRect) {
    let cx = area.midX
    let cy = area.midY - 24
    stateIcon.frame = CGRect(x: cx - 40, y: cy - 68, width: 80, height: 80)
    spinner.center = CGPoint(x: cx, y: cy - 28)
    message.frame = CGRect(x: area.minX + 80, y: cy + 20, width: max(200, area.width - 160), height: 110)
  }

  func refreshPlaybackIndicators() {
    if page == "home" {
      homePill?.refresh(current: Player.main.current, cover: Player.main.cover)
      view.setNeedsLayout()
    }
    for cell in collection.visibleCells {
      (cell as? Card)?.refreshPlayingState()
      (cell as? TrackRowCell)?.refreshAppearance()
    }
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    if page == "home" { updateHomeHeaderText() }
    for cell in collection.visibleCells {
      (cell as? Card)?.refreshPlayingState()
      (cell as? TrackRowCell)?.refreshAppearance()
    }
    if page != "search"
      && (!loaded || page == "library"
        || (page == "home" && Date().timeIntervalSince(lastFetch) > 1800))
    {
      fetch()
    }
  }

  deinit {
    ambientTask?.cancel()
    detailCoverTask?.cancel()
    running?.cancel()
  }

  @objc func search() {
    guard let text = query.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty
    else { return }
    fetch(text)
  }

  func textFieldShouldReturn(_ textField: UITextField) -> Bool {
    textField.resignFirstResponder()
    return true
  }

  func fetch(_ term: String = "") {
    running?.cancel()
    if rows.isEmpty { showEmptyState(symbol: nil, text: "正在加载…", loading: true) }
    running = Task {
      guard let music = Player.main.music else { return }
      do {
        let result: [Shelf]
        if let focusItem {
          result = try await music.open(focusItem)
        } else if page == "search" {
          result = try await music.search(term)
        } else if page == "library" {
          result = try await music.library()
        } else {
          result = try await music.home()
        }
        if Task.isCancelled { return }
        loaded = true
        lastFetch = Date()
        rows = result.filter { !$0.items.isEmpty }
        for section in rows.indices {
          guard let feed = rows[section].feed else { continue }
          feed.onBrowse = { [weak self, weak feed] fresh in
            guard let self, let feed, self.rows.indices.contains(section),
              self.rows[section].feed === feed else { return }
            let start = self.rows[section].items.count
            self.rows[section].items += fresh
            self.collection.insertItems(at: fresh.indices.map { IndexPath(item: start + $0, section: section) })
          }
        }
        if rows.isEmpty {
          showEmptyState(symbol: "music.note.list", text: "没有找到内容")
        } else {
          showEmptyState(symbol: nil, text: nil)
        }
        if page == "home", let firstItem = rows.first?.items.first {
          updateAmbient(for: firstItem)
          homePill?.refresh(current: Player.main.current, cover: Player.main.cover)
        }
        updateDetailSummary()
        collection.reloadData()
        setNeedsFocusUpdate()
      } catch {
        if !Task.isCancelled {
          loaded = false
          rows = []
          collection.reloadData()
          showEmptyState(symbol: "wifi.exclamationmark", text: error.localizedDescription)
        }
      }
    }
  }

  func collectionView(
    _ collectionView: UICollectionView,
    didUpdateFocusIn context: UICollectionViewFocusUpdateContext,
    with coordinator: UIFocusAnimationCoordinator
  ) {
    if let path = context.nextFocusedIndexPath, rows.indices.contains(path.section) {
      if page == "home", rows[path.section].items.indices.contains(path.item) {
        updateAmbient(for: rows[path.section].items[path.item])
      }
      rows[path.section].feed?.prefetch(near: path.item)
    }
  }

  func numberOfSections(in collectionView: UICollectionView) -> Int { rows.count }

  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int)
    -> Int
  { rows[section].items.count }

  func collectionView(_ collectionView: UICollectionView, cellForItemAt path: IndexPath)
    -> UICollectionViewCell
  {
    let item = rows[path.section].items[path.item]
    if page == "detail" {
      let cell =
        collectionView.dequeueReusableCell(withReuseIdentifier: "track", for: path)
        as! TrackRowCell
      cell.configure(item, index: path.item)
      return cell
    }
    let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "card", for: path) as! Card
    cell.set(item)
    return cell
  }

  func collectionView(
    _ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
    at path: IndexPath
  ) -> UICollectionReusableView {
    let header =
      collectionView.dequeueReusableSupplementaryView(
        ofKind: kind, withReuseIdentifier: "title", for: path) as! RowTitle
    let shelf = rows[path.section]
    header.title.text = shelf.title
    header.count.text = shelf.feed != nil ? "· 持续推荐" : "\(shelf.items.count) 项"
    header.setNeedsLayout()
    return header
  }

  func collectionView(_ collectionView: UICollectionView, didSelectItemAt path: IndexPath) {
    let list = rows[path.section].items
    let item = list[path.item]
    if item.kind == "track" {
      Player.main.select(list, at: path.item, feed: rows[path.section].feed)
      App.current.showNowPlaying()
    } else {
      navigationController?.pushViewController(Browser("detail", item), animated: true)
    }
  }
}
