version 1.0

workflow calculate_pc_covariances {
    input {
        String analysis
        String cluster
        Boolean adjusted
        String workspace_namespace
        String workspace_name
        String out_file_prefix
    }

    call find_sumstats_files {
        input:
            analysis = analysis,
            cluster = cluster,
            adjusted = adjusted,
            workspace_namespace = workspace_namespace,
            workspace_name = workspace_name
    }

    call get_covariance_matrix {
        input:
            sumstats_files = find_sumstats_files.sumstats_files,
            out_file_prefix = out_file_prefix
    }

    output {
        File pc_covariances_file = get_covariance_matrix.covariance_matrix_file
        #Array[File] sumstats_files = find_sumstats_files.sumstats_files
    }
}

task find_sumstats_files {
    input {
        String analysis
        String cluster
        Boolean adjusted
        String workspace_namespace
        String workspace_name
    }

    String analysis_type = if adjusted then "adjusted" else "unadjusted"
    command <<<
        R << RSCRIPT
        library(AnVIL)
        library(tidyverse)

        sumstats = avtable(
            "sumstats_~{analysis_type}",
            namespace = "~{workspace_namespace}",
            name = "~{workspace_name}"
        ) %>%
            filter(analysis == "~{analysis}", cluster == "~{cluster}")
        print(sumstats)

        writeLines(sumstats[["sumstat_file"]], "sumstats_files.txt")


        RSCRIPT
    >>>

    output {
        Array[String] sumstats_files = read_lines("sumstats_files.txt")
    }

    runtime {
        docker: "uwgac/anvildatamodels:0.8.1"
        memory: "32 GB"
        disks: "local-disk 100 SSD"
    }
}

task get_covariance_matrix {
    input {
        Array[File] sumstats_files
        String out_file_prefix
        Array[String] variables = [
            "PC1", "PC2", "PC3", "PC4", "PC5", "PC6", "PC7", "PC8", "PC9", "PC10",
            "PC11", "PC12", "PC13", "PC14", "PC15", "PC16", "PC17", "PC18", "PC19", "PC20",
            "PC21", "PC22", "PC23", "PC24", "PC25", "PC26", "PC27", "PC28", "PC29", "PC30",
            "PC31", "PC32", "PC33", "PC34", "PC35"
        ]
    }

    command <<<
        R << RSCRIPT
        library(tidyverse)
        library(glue)

        sumstats_files = c("~{sep=' ' sumstats_files}") %>% str_split(" ") %>% unlist()
        print(sumstats_files)

        variables = c("~{sep=' ' variables}") %>% str_split(" ") %>% unlist()
        print(variables)

        # Set up variables to hold loop items
        nobs_list = list()
        colsums_list = list()
        xx_list = list()

        for (i in seq_along(sumstats_files)) {
            print(glue("Processing file {i}: {sumstats_files[i]}"))
            # Read in the file
            sumstats = readRDS(sumstats_files[i])
            # Calculate the number of observations
            nobs_list[[i]] = attr(sumstats, "nobs")
            # Extract the xx covariance matrix for the PCs
            this_xx = sumstats[["xx"]]
            stopifnot(all(variables %in% colnames(this_xx)))
            xx_list[[i]] = this_xx[variables, variables]
            # Get the mean value for this sumstats file
            this_colsum = attr(sumstats, "colsum")
            stopifnot(all(variables %in% names(this_colsum)))
            colsums_list[[i]] = this_colsum[variables]
        }

        # Total number of samples
        n_total = nobs_list %>% unlist() %>% sum()
        print(glue("Total number of samples: {n_total}"))

        # Calculate total crossproduct
        print("Calculating total crossproduct...")
        xx_total = xx_list  %>% reduce(`+`)
        print("First 5x5 of total crossproduct:")
        print(xx_total[1:5, 1:5])

        # Overall colsum
        colsum_total = colsums_list %>% bind_rows() %>% colSums()
        mean_total = colsum_total / n_total
        print(glue("Overall means:"))
        print(mean_total)

        # Calculate adjustments for difference from the mean
        print("Calculating contirubtion of crossproducts and mean adjustments...")
        # Create matrices of hte correct shape/names but filled with zeroes
        xx_total = colsums_list[[1]] * 0
        adj_total = xx_total * 0
        for (i in seq_along(colsums_list)) {
            xx_total = xx_total + xx_list[[i]]
            this_mean = colsums_list[[i]] / nobs_list[i]
            mean_diff = this_mean - mean_total
            adj_total = adj_total + (mean_diff %*% t(mean_diff)) * attr(sumstats, "nobs")
        }
        print("First 5x5 of crossproduct matrix:")
        print(xx_total[1:5, 1:5])
        print("First 5x5 of adjustment matrix:")
        print(adj_total[1:5, 1:5])

        # Calculate the overall covariance matrix
        print("Calculating overall covariance matrix...")
        pc_covariances = (xx_total + adj_total) / n_total
        print("First 5x5 of overall covariance matrix:")
        print(pc_covariances[1:5, 1:5])
        
        save(pc_covariances, file = "~{out_file_prefix}_pc_covariances.rds")
        RSCRIPT       
    >>>

    output {
        File covariance_matrix_file = "~{out_file_prefix}_pc_covariances.rds"
    }

    runtime {
        docker: "rocker/tidyverse:4.3.1"
        memory: "32 GB"
        disks: "local-disk 100 SSD"
    }
}
