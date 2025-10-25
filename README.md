# academin_len

A new Flutter project: Academic Lens.

## Getting Started

This project is a starting point for a Flutter application that leverages the Gemini API for academic concept extraction from images.

### Resources

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)
- [Flutter online documentation](https://docs.flutter.dev/), which offers tutorials, samples, guidance on mobile development, and a full API reference.

## Features

- **Gemini API Integration**: Analyzes images to identify and explain key academic terms.
- **Local Storage (Hive)**: Saves past analysis results locally for quick access.
- **History Screen**: View a list of all previously extracted concepts.
  - **Search Functionality**: Filter concepts by term, explanation, or category.
  - **Category Filter**: Select specific categories to narrow down the displayed concepts.
- **Zoomable Image Preview**: Tap on the analyzed image to view a full-screen, zoomable version.

## How to Run

To get this project up and running on your local machine, follow these steps:

1.  **Clone the repository:**
    ```bash
    git clone https://github.com/Sakchan-MC/DPU-IT374_Academic-lens
    cd academin_len
    ```

2.  **Set up Environment Variables:**
    Create a `.env` file in the root of your project (e.g., `academin_len/.env`). This file will store your sensitive API key and preferred Gemini model. Add the following content, replacing `"YOUR_API_KEY"` with your actual Gemini API key and choosing a suitable model (e.g., `gemini-2.5-flash-lite`):
    ```
    GEMINI_API_KEY="YOUR_API_KEY"
    GEMINI_API_MODEL="gemini-2.5-flash-lite"
    ```
    **Important:** Ensure you add `.env` to your `.gitignore` file to prevent your API key from being committed to version control.

3.  **Install dependencies:**
    ```bash
    flutter pub get
    ```

4.  **Run the code generator:**
    This step is crucial for Hive local storage to generate necessary adapter files. If you skip this, the app will not function correctly.
    ```bash
    flutter pub run build_runner build --delete-conflicting-outputs
    ```

5.  **Run the app:**
    ```bash
    flutter run
    ```
    If you are running on an Android emulator or device, ensure it's connected and running before executing this command.
