# ASCII CAM App Store Package

Prepared for version `1.0` build `4` on December 2, 2026.

## App Record

- App Store name: `ASCII CAM: Retro Camera`
- Home screen name: `ASCII CAM`
- Bundle ID: `com.lutan.asciicam`
- SKU: `ASCIICAM-IOS-001`
- Primary language: English (U.S.)
- Recommended primary category: Photo & Video
- Recommended secondary category: Graphics & Design
- Recommended price: Free
- Suggested copyright: `2026 LU TAN`

## URLs

Publish the files in `web/` before entering these URLs in App Store Connect.

- Privacy Policy: `https://narss711.github.io/ASCIICAM/privacy.html`
- Support: `https://narss711.github.io/ASCIICAM/support.html`
- Support fallback: `https://github.com/narss711/ASCIICAM/issues`

## Screenshots

- iPhone final screenshots: `screenshots/iphone/`
- Required size supplied: `1206 x 2622` high-quality JPEG without transparency
- App Store icon: `icon/app-icon-1024.png`
- Icon source image: `source/ascii-cam-icon-original.png`
- iPad source check: `source/ipad-check.png`
- iPad 13-inch upload size required: `2064 x 2752` or `2048 x 2732` PNG/JPG, without transparency

The iPhone screenshots were captured from the physical app on an iPhone 17 Pro. A final iPad screenshot still needs to be captured from a 13-inch iPad with a working camera feed; the simulator cannot provide a truthful live-camera image.

## App Privacy Answers

- Data collected: No data collected
- Tracking: No
- Third-party advertising: No
- Account required: No
- Camera processing: On device
- Photos access: Add-only, initiated by the user

Reconfirm these answers whenever analytics, crash reporting, advertising, cloud sync, accounts, or other network services are added.

## Review and Compliance

- Age rating: answer all objectionable-content questions as `None`; expected rating is 4+
- Export compliance: no custom or non-exempt encryption is implemented by the app
- Content rights: the app does not stream or redistribute third-party media
- App Review contact: enter a real monitored name, phone number, and email in App Store Connect
- Review notes: use `metadata/en-US/review_notes.txt`

## Submission Checklist

- [x] App record created
- [x] Version 1.0 build 1 uploaded (superseded by the CRT icon update)
- [x] Version 1.0 build 2 prepared (superseded by the supplied icon)
- [x] Version 1.0 build 3 prepared with the supplied icon
- [x] Version 1.0 build 4 prepared with the color control panel and saved palette support
- [x] English metadata prepared
- [x] Simplified Chinese metadata prepared
- [x] Four iPhone screenshots captured and validated
- [x] Privacy policy and support pages prepared
- [ ] Publish privacy and support pages to a public URL
- [ ] Capture at least one live 13-inch iPad screenshot, or explicitly change the app to iPhone-only before the next build
- [ ] Enter a monitored App Review contact
- [ ] Complete age rating and App Privacy questionnaires
- [x] Archive version 1.0 build 3 with the supplied icon
- [x] Upload version 1.0 build 3 to App Store Connect
- [x] Archive version 1.0 build 4 with the updated color panel
- [x] Upload version 1.0 build 4 to App Store Connect
- [ ] Choose build 4 for the 1.0 App Store version after processing completes
- [ ] Account Holder accepts the updated Paid Applications Schedule in App Store Connect Business
- [ ] Submit for review

The build 3 archive is at `/private/tmp/ASCIICAM-1.0-3.xcarchive`. App Store Connect accepted the upload on October 16, 2026; processing is pending.

The build 4 archive is at `/private/tmp/ASCIICAM-1.0-4.xcarchive`. App Store Connect accepted the upload on December 2, 2026; processing is pending.

## Apple Requirements Checked

- At least one screenshot and up to ten per required device size
- iPhone Dynamic Island medium display screenshot required
- iPad 13-inch screenshot required because the current target supports iPad
- Screenshots must be PNG/JPG with no alpha channel
- Subtitle limit: 30 characters
- Promotional text limit: 170 characters
- Description limit: 4,000 characters
- Keywords limit: 100 bytes
