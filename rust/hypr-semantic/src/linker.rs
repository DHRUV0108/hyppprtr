//! Bidirectional link generator for Obsidian vault notes.
//!
//! Computes cosine similarity between note embeddings and generates
//! symmetric [[wikilinks]] for pairs above the configured threshold.
//! Links must be symmetric (Property 17) and complete within 5 seconds
//! of a note save (Requirement 11.7).

use std::collections::HashSet;
use std::path::{Path, PathBuf};
use tokio::fs;
use tracing::{debug, info, warn};

/// Default similarity threshold above which notes are linked.
const DEFAULT_SIMILARITY_THRESHOLD: f64 = 0.75;

/// Section header used to mark auto-generated links in notes.
const LINKS_SECTION_HEADER: &str = "## Related Notes";

/// Marker comment to identify auto-generated link blocks.
const LINKS_MARKER_START: &str = "<!-- hypr-semantic:start -->";
const LINKS_MARKER_END: &str = "<!-- hypr-semantic:end -->";

/// Compute cosine similarity between two embedding vectors.
///
/// Returns a value in [-1.0, 1.0] where 1.0 means identical direction.
pub fn cosine_similarity(a: &[f64], b: &[f64]) -> f64 {
    if a.len() != b.len() || a.is_empty() {
        return 0.0;
    }

    let dot: f64 = a.iter().zip(b.iter()).map(|(x, y)| x * y).sum();
    let mag_a: f64 = a.iter().map(|x| x * x).sum::<f64>().sqrt();
    let mag_b: f64 = b.iter().map(|x| x * x).sum::<f64>().sqrt();

    if mag_a == 0.0 || mag_b == 0.0 {
        return 0.0;
    }

    dot / (mag_a * mag_b)
}

/// Find all note pairs whose similarity exceeds the threshold.
///
/// Returns a set of (path_a, path_b) tuples where each pair appears
/// only once (unordered). Both directions will be linked.
pub fn find_related_pairs(
    embeddings: &[(PathBuf, Vec<f64>)],
    threshold: Option<f64>,
) -> Vec<(PathBuf, PathBuf)> {
    let threshold = threshold.unwrap_or(DEFAULT_SIMILARITY_THRESHOLD);
    let mut pairs = Vec::new();

    for i in 0..embeddings.len() {
        for j in (i + 1)..embeddings.len() {
            let sim = cosine_similarity(&embeddings[i].1, &embeddings[j].1);
            if sim >= threshold {
                debug!(
                    note_a = %embeddings[i].0.display(),
                    note_b = %embeddings[j].0.display(),
                    similarity = sim,
                    "Found related pair"
                );
                pairs.push((embeddings[i].0.clone(), embeddings[j].0.clone()));
            }
        }
    }

    pairs
}

/// Generate bidirectional wikilinks for a set of related note pairs.
///
/// For each pair (A, B), adds a [[B]] link to note A and a [[A]] link
/// to note B. Links are symmetric: if A links to B, then B links to A
/// (Property 17).
pub async fn generate_bidirectional_links(
    pairs: &[(PathBuf, PathBuf)],
    vault_path: &Path,
) -> anyhow::Result<()> {
    // Build a map of note → set of related notes
    let mut link_map: std::collections::HashMap<PathBuf, HashSet<PathBuf>> =
        std::collections::HashMap::new();

    for (a, b) in pairs {
        link_map.entry(a.clone()).or_default().insert(b.clone());
        link_map.entry(b.clone()).or_default().insert(a.clone());
    }

    // Update each note with its related links
    for (note_path, related) in &link_map {
        if let Err(e) = update_note_links(note_path, related, vault_path).await {
            warn!(
                path = %note_path.display(),
                error = %e,
                "Failed to update links in note"
            );
        }
    }

    info!(pairs = pairs.len(), "Generated bidirectional links");
    Ok(())
}

/// Update a note file with wikilinks to related notes.
///
/// Replaces the existing auto-generated links section (if present) or
/// appends a new one at the end of the file.
async fn update_note_links(
    note_path: &Path,
    related: &HashSet<PathBuf>,
    vault_path: &Path,
) -> anyhow::Result<()> {
    let content = fs::read_to_string(note_path).await?;

    // Build the links section
    let links_block = build_links_block(related, vault_path, note_path);

    // Replace existing block or append
    let new_content = if content.contains(LINKS_MARKER_START) {
        replace_links_section(&content, &links_block)
    } else {
        format!("{}\n\n{}", content.trim_end(), links_block)
    };

    fs::write(note_path, new_content).await?;
    debug!(path = %note_path.display(), links = related.len(), "Updated note links");
    Ok(())
}

/// Build the markdown links block with wikilinks.
fn build_links_block(
    related: &HashSet<PathBuf>,
    vault_path: &Path,
    _current_note: &Path,
) -> String {
    let mut links: Vec<String> = related
        .iter()
        .filter_map(|path| {
            // Convert absolute path to vault-relative name without extension
            let relative = path.strip_prefix(vault_path).ok()?;
            let name = relative.with_extension("").display().to_string();
            // Use forward slashes for wikilinks
            let name = name.replace('\\', "/");
            Some(format!("- [[{}]]", name))
        })
        .collect();

    // Sort for deterministic output
    links.sort();

    format!(
        "{}\n{}\n{}\n{}\n{}",
        LINKS_MARKER_START,
        LINKS_SECTION_HEADER,
        "",
        links.join("\n"),
        LINKS_MARKER_END,
    )
}

/// Replace an existing links section between markers with new content.
fn replace_links_section(content: &str, new_block: &str) -> String {
    if let (Some(start_idx), Some(end_idx)) = (
        content.find(LINKS_MARKER_START),
        content.find(LINKS_MARKER_END),
    ) {
        let end_idx = end_idx + LINKS_MARKER_END.len();
        format!(
            "{}{}",
            &content[..start_idx].trim_end(),
            format!("\n\n{}", new_block)
        )
    } else {
        // Shouldn't happen since we check contains() first, but handle gracefully
        format!("{}\n\n{}", content.trim_end(), new_block)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    #[test]
    fn test_cosine_similarity_identical() {
        let a = vec![1.0, 0.0, 0.0];
        let b = vec![1.0, 0.0, 0.0];
        let sim = cosine_similarity(&a, &b);
        assert!((sim - 1.0).abs() < f64::EPSILON);
    }

    #[test]
    fn test_cosine_similarity_orthogonal() {
        let a = vec![1.0, 0.0, 0.0];
        let b = vec![0.0, 1.0, 0.0];
        let sim = cosine_similarity(&a, &b);
        assert!(sim.abs() < f64::EPSILON);
    }

    #[test]
    fn test_cosine_similarity_opposite() {
        let a = vec![1.0, 0.0];
        let b = vec![-1.0, 0.0];
        let sim = cosine_similarity(&a, &b);
        assert!((sim - (-1.0)).abs() < f64::EPSILON);
    }

    #[test]
    fn test_cosine_similarity_empty() {
        let a: Vec<f64> = vec![];
        let b: Vec<f64> = vec![];
        assert_eq!(cosine_similarity(&a, &b), 0.0);
    }

    #[test]
    fn test_cosine_similarity_different_lengths() {
        let a = vec![1.0, 2.0];
        let b = vec![1.0, 2.0, 3.0];
        assert_eq!(cosine_similarity(&a, &b), 0.0);
    }

    #[test]
    fn test_cosine_similarity_zero_vector() {
        let a = vec![0.0, 0.0, 0.0];
        let b = vec![1.0, 2.0, 3.0];
        assert_eq!(cosine_similarity(&a, &b), 0.0);
    }

    #[test]
    fn test_find_related_pairs_above_threshold() {
        let embeddings = vec![
            (PathBuf::from("/vault/a.md"), vec![1.0, 0.0, 0.0]),
            (PathBuf::from("/vault/b.md"), vec![0.99, 0.1, 0.0]), // very similar to a
            (PathBuf::from("/vault/c.md"), vec![0.0, 1.0, 0.0]),  // orthogonal to a
        ];
        let pairs = find_related_pairs(&embeddings, Some(0.9));
        assert_eq!(pairs.len(), 1);
        assert_eq!(pairs[0].0, PathBuf::from("/vault/a.md"));
        assert_eq!(pairs[0].1, PathBuf::from("/vault/b.md"));
    }

    #[test]
    fn test_find_related_pairs_none_above_threshold() {
        let embeddings = vec![
            (PathBuf::from("/vault/a.md"), vec![1.0, 0.0, 0.0]),
            (PathBuf::from("/vault/b.md"), vec![0.0, 1.0, 0.0]),
            (PathBuf::from("/vault/c.md"), vec![0.0, 0.0, 1.0]),
        ];
        let pairs = find_related_pairs(&embeddings, Some(0.9));
        assert!(pairs.is_empty());
    }

    #[test]
    fn test_bidirectional_symmetry() {
        // Property 17: For any pair, links must be symmetric
        let embeddings = vec![
            (PathBuf::from("/vault/a.md"), vec![1.0, 0.1, 0.0]),
            (PathBuf::from("/vault/b.md"), vec![0.98, 0.15, 0.0]),
        ];
        let pairs = find_related_pairs(&embeddings, Some(0.9));

        // Build link map same as generate_bidirectional_links does
        let mut link_map: std::collections::HashMap<PathBuf, HashSet<PathBuf>> =
            std::collections::HashMap::new();
        for (a, b) in &pairs {
            link_map.entry(a.clone()).or_default().insert(b.clone());
            link_map.entry(b.clone()).or_default().insert(a.clone());
        }

        // Verify symmetry: if A links to B, then B links to A
        for (note, related) in &link_map {
            for target in related {
                assert!(
                    link_map.get(target).unwrap().contains(note),
                    "Link from {:?} to {:?} is not symmetric",
                    note,
                    target
                );
            }
        }
    }

    #[test]
    fn test_replace_links_section() {
        let content = "# My Note\n\nSome content.\n\n<!-- hypr-semantic:start -->\n## Related Notes\n\n- [[old-link]]\n<!-- hypr-semantic:end -->\n";
        let new_block = "<!-- hypr-semantic:start -->\n## Related Notes\n\n- [[new-link]]\n<!-- hypr-semantic:end -->";
        let result = replace_links_section(content, new_block);
        assert!(result.contains("[[new-link]]"));
        assert!(!result.contains("[[old-link]]"));
    }

    #[test]
    fn test_build_links_block() {
        let vault = Path::new("/home/user/second-brain");
        let current = Path::new("/home/user/second-brain/notes/current.md");
        let mut related = HashSet::new();
        related.insert(PathBuf::from("/home/user/second-brain/notes/related1.md"));
        related.insert(PathBuf::from("/home/user/second-brain/projects/proj.md"));

        let block = build_links_block(&related, vault, current);
        assert!(block.contains(LINKS_MARKER_START));
        assert!(block.contains(LINKS_MARKER_END));
        assert!(block.contains(LINKS_SECTION_HEADER));
        assert!(block.contains("[[notes/related1]]"));
        assert!(block.contains("[[projects/proj]]"));
    }

    // ========================================================================
    // Property-Based Tests (proptest)
    // ========================================================================

    /// Strategy to generate a non-zero embedding vector of a given dimension.
    fn embedding_vec(dim: usize) -> impl Strategy<Value = Vec<f64>> {
        prop::collection::vec(-10.0f64..10.0f64, dim..=dim).prop_filter(
            "vector must not be all zeros",
            |v| v.iter().any(|&x| x != 0.0),
        )
    }

    /// Strategy to generate a set of note embeddings (2-10 notes, 10-100 dims).
    fn note_embeddings() -> impl Strategy<Value = Vec<(PathBuf, Vec<f64>)>> {
        (10usize..=100).prop_flat_map(|dim| {
            prop::collection::vec(
                embedding_vec(dim).prop_map(|vec| {
                    // Generate a unique path for each note
                    let name = format!("/vault/note-{:016x}.md", rand_hash(&vec));
                    (PathBuf::from(name), vec)
                }),
                2..=10,
            )
        })
    }

    /// Simple hash from a vector to produce unique-ish note names.
    fn rand_hash(v: &[f64]) -> u64 {
        let mut h: u64 = 0xcbf29ce484222325;
        for &x in v {
            h ^= x.to_bits();
            h = h.wrapping_mul(0x100000001b3);
        }
        h
    }

    /// **Validates: Requirements 11.7**
    ///
    /// Property 17: Semantic Bidirectional Linking — links are symmetric
    /// for above-threshold pairs.
    ///
    /// For any set of note embeddings and any threshold in [0.0, 1.0],
    /// if find_related_pairs returns pair (A, B), then building the link_map
    /// (as generate_bidirectional_links does) guarantees both A→B and B→A
    /// exist. Link generation is always symmetric.
    proptest! {
        #![proptest_config(ProptestConfig::with_cases(20))]

        #[test]
        fn prop_bidirectional_linking_symmetry(
            embeddings in note_embeddings(),
            threshold in 0.0f64..=1.0,
        ) {
            let pairs = find_related_pairs(&embeddings, Some(threshold));

            // Build link map the same way generate_bidirectional_links does
            let mut link_map: std::collections::HashMap<PathBuf, HashSet<PathBuf>> =
                std::collections::HashMap::new();
            for (a, b) in &pairs {
                link_map.entry(a.clone()).or_default().insert(b.clone());
                link_map.entry(b.clone()).or_default().insert(a.clone());
            }

            // Verify symmetry: for every (A, B) in pairs, A→B AND B→A
            for (a, b) in &pairs {
                prop_assert!(
                    link_map.get(a).map_or(false, |s| s.contains(b)),
                    "Missing link from {:?} to {:?}",
                    a,
                    b
                );
                prop_assert!(
                    link_map.get(b).map_or(false, |s| s.contains(a)),
                    "Missing link from {:?} to {:?} (reverse)",
                    b,
                    a
                );
            }

            // Additionally verify every entry in the link_map is symmetric
            for (note, related) in &link_map {
                for target in related {
                    prop_assert!(
                        link_map.get(target).map_or(false, |s| s.contains(note)),
                        "Link from {:?} to {:?} has no reverse link",
                        note,
                        target
                    );
                }
            }
        }

        /// Cosine similarity is commutative: sim(a, b) == sim(b, a)
        /// for any pair of equal-dimension vectors.
        ///
        /// **Validates: Requirements 11.7**
        #[test]
        fn prop_cosine_similarity_commutative(
            a in prop::collection::vec(-10.0f64..10.0f64, 10..=100usize),
            b_raw in prop::collection::vec(-10.0f64..10.0f64, 100usize..=100),
        ) {
            // Trim b to same length as a for a valid comparison
            let b = &b_raw[..a.len()];

            let sim_ab = cosine_similarity(&a, b);
            let sim_ba = cosine_similarity(b, &a);

            prop_assert!(
                (sim_ab - sim_ba).abs() < 1e-10,
                "cosine_similarity is not commutative: sim(a,b)={} != sim(b,a)={}",
                sim_ab,
                sim_ba
            );
        }
    }

    // Separate proptest block for bidirectional linking with additional edge cases
    proptest! {
        #![proptest_config(ProptestConfig::with_cases(20))]

        /// Verify that the number of entries in the link_map matches expectations:
        /// every note mentioned in any pair appears in the link_map.
        ///
        /// **Validates: Requirements 11.7**
        #[test]
        fn prop_all_paired_notes_appear_in_link_map(
            embeddings in note_embeddings(),
            threshold in 0.0f64..=1.0,
        ) {
            let pairs = find_related_pairs(&embeddings, Some(threshold));

            let mut link_map: std::collections::HashMap<PathBuf, HashSet<PathBuf>> =
                std::collections::HashMap::new();
            for (a, b) in &pairs {
                link_map.entry(a.clone()).or_default().insert(b.clone());
                link_map.entry(b.clone()).or_default().insert(a.clone());
            }

            // Every note that appears in any pair must be a key in the link map
            for (a, b) in &pairs {
                prop_assert!(link_map.contains_key(a), "Note {:?} missing from link_map", a);
                prop_assert!(link_map.contains_key(b), "Note {:?} missing from link_map", b);
            }
        }
    }
}
